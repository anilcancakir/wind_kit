import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:wind_kit/wind_kit.dart';

/// The table Android 14 applies at the 1.3 font size setting: text up to 12 px
/// grows by 1.3, 14 px by 1.34, 16 px by 1.26 and 30 px not at all.
class _AndroidTextScaler extends TextScaler {
  const _AndroidTextScaler();

  static const List<(double, double)> _table = [
    (8, 10.4),
    (10, 13),
    (12, 15.6),
    (14, 18.8),
    (18, 21.6),
    (20, 23.6),
    (24, 26.4),
    (30, 30),
    (100, 100),
  ];

  @override
  double scale(double fontSize) {
    var (double from, double fromScaled) = (0.0, 0.0);
    for (final (double to, double toScaled) in _table) {
      if (fontSize <= to) {
        return fromScaled +
            (fontSize - from) * (toScaled - fromScaled) / (to - from);
      }
      (from, fromScaled) = (to, toScaled);
    }

    return fontSize;
  }

  @override
  double get textScaleFactor => 1.3;
}

/// Grows 1 px text by 1.4 and body text by 1.2.
class _SmallTextOnlyScaler extends TextScaler {
  const _SmallTextOnlyScaler();

  @override
  double scale(double fontSize) => fontSize * (fontSize < 10 ? 1.4 : 1.2);

  @override
  double get textScaleFactor => 1.4;
}

class _Counter extends StatefulWidget {
  const _Counter();

  @override
  State<_Counter> createState() => _CounterState();
}

class _CounterState extends State<_Counter> {
  @override
  Widget build(BuildContext context) => const SizedBox(width: 10, height: 10);
}

void main() {
  setUp(WindParser.clearCache);
  tearDown(() {
    WindPerfCounters.enabled = false;
    WindParser.clearCache();
  });

  /// Pumps [child] once under a text scaler the returned notifier changes: a
  /// new value reaches only the widgets that depend on it.
  Future<ValueNotifier<TextScaler>> pumpScaled(
    WidgetTester tester,
    Widget child, {
    TextScaler scaler = TextScaler.noScaling,
    WindThemeData? theme,
  }) async {
    final ValueNotifier<TextScaler> notifier = ValueNotifier<TextScaler>(
      scaler,
    );
    addTearDown(notifier.dispose);
    await tester.pumpWidget(
      MaterialApp(
        home: WindTheme(
          data: theme ?? WindThemeData(),
          child: Builder(
            builder: (context) {
              final MediaQueryData data = MediaQuery.of(context);

              return ValueListenableBuilder<TextScaler>(
                valueListenable: notifier,
                builder: (_, TextScaler value, Widget? child) => MediaQuery(
                  data: data.copyWith(textScaler: value),
                  child: child!,
                ),
                child: Align(alignment: Alignment.topLeft, child: child),
              );
            },
          ),
        ),
      ),
    );

    return notifier;
  }

  const Key box = Key('box');
  const Key content = Key('content');

  /// A box whose inset is 8 at the regular text size and 32 at a large one.
  Widget paddedBox({
    String className = 'p-2 large-text:p-8',
    Set<String>? states,
  }) => WDiv(
    key: box,
    className: className,
    states: states,
    child: const SizedBox(key: content, width: 10, height: 10),
  );

  double inset(WidgetTester tester) =>
      tester.getTopLeft(find.byKey(content)).dx -
      tester.getTopLeft(find.byKey(box)).dx;

  group('WDiv large-text: threshold', () {
    for (final (double scale, int columns) in [(1.29, 4), (1.3, 2), (2.0, 2)]) {
      testWidgets('a grid has $columns columns at $scale', (tester) async {
        await pumpScaled(
          tester,
          WDiv(
            className: 'grid grid-cols-4 large-text:grid-cols-2 gap-2',
            children: [
              for (int i = 0; i < 4; i++) SizedBox(key: Key('$i'), height: 10),
            ],
          ),
          scaler: TextScaler.linear(scale),
        );

        final double top = tester.getTopLeft(find.byKey(const Key('0'))).dy;
        final int firstRow = [
          for (int i = 0; i < 4; i++)
            if (tester.getTopLeft(find.byKey(Key('$i'))).dy == top) i,
        ].length;
        expect(firstRow, columns);
      });
    }

    testWidgets('follows the theme largeTextScale', (tester) async {
      final notifier = await pumpScaled(
        tester,
        paddedBox(),
        scaler: const TextScaler.linear(1.5),
        theme: WindThemeData(largeTextScale: 1.6),
      );
      expect(inset(tester), 8);

      notifier.value = const TextScaler.linear(1.6);
      await tester.pump();
      expect(inset(tester), 32);
    });

    testWidgets('reads a non-linear scaler at the body size', (tester) async {
      final notifier = await pumpScaled(
        tester,
        paddedBox(),
        scaler: const _AndroidTextScaler(),
      );
      expect(inset(tester), 32);

      notifier.value = const _SmallTextOnlyScaler();
      await tester.pump();
      expect(inset(tester), 8);
    });

    testWidgets('follows MediaQuery.withClampedTextScaling', (tester) async {
      await pumpScaled(
        tester,
        MediaQuery.withClampedTextScaling(
          maxScaleFactor: 1.2,
          child: paddedBox(),
        ),
        scaler: const TextScaler.linear(2),
      );
      expect(inset(tester), 8);
    });
  });

  group('WDiv large-text: on a text size change', () {
    testWidgets('restyles both ways, with no stale entry', (tester) async {
      final notifier = await pumpScaled(tester, paddedBox());

      for (int round = 0; round < 2; round++) {
        notifier.value = TextScaler.noScaling;
        await tester.pump();
        expect(inset(tester), 8);

        notifier.value = const TextScaler.linear(1.5);
        await tester.pump();
        expect(inset(tester), 32);
      }
    });

    testWidgets('restyles a prefix that comes from an alias', (tester) async {
      final notifier = await pumpScaled(
        tester,
        paddedBox(className: 'tile'),
        theme: WindThemeData(aliases: {'tile': 'p-2 large-text:p-8'}),
      );
      expect(inset(tester), 8);

      notifier.value = const TextScaler.linear(1.5);
      await tester.pump();
      expect(inset(tester), 32);
    });

    testWidgets('restyles a className with a state behind the prefix', (
      tester,
    ) async {
      final notifier = await pumpScaled(
        tester,
        paddedBox(className: 'large-text:p-4 large-text:selected:border-8'),
        scaler: const TextScaler.linear(1.5),
      );
      expect(inset(tester), 16);

      notifier.value = TextScaler.noScaling;
      await tester.pump();
      expect(inset(tester), 0);
    });

    for (final String className in [
      'large-text:p-8 large-text:bg-red-500 large-text:m-2 '
          'large-text:w-40 large-text:opacity-50',
      'p-8 m-2 large-text:p-0 large-text:m-0',
    ]) {
      testWidgets('keeps the State of the children of $className', (
        tester,
      ) async {
        final notifier = await pumpScaled(
          tester,
          WDiv(className: className, child: const _Counter()),
        );
        final State before = tester.state(find.byType(_Counter));

        for (final double scale in [1.5, 1]) {
          notifier.value = TextScaler.linear(scale);
          await tester.pump();
          expect(tester.state(find.byType(_Counter)), same(before));
        }
      });
    }

    testWidgets('leaves a theme breakpoint of the same name a breakpoint', (
      tester,
    ) async {
      await pumpScaled(
        tester,
        paddedBox(),
        scaler: const TextScaler.linear(1.5),
        theme: WindThemeData(screens: {'large-text': 9000}),
      );
      expect(inset(tester), 8);
    });

    testWidgets('rebuilds only the widgets that name the prefix', (
      tester,
    ) async {
      final notifier = await pumpScaled(
        tester,
        Column(
          children: [
            for (int i = 0; i < 20; i++)
              WDiv(className: 'w-$i hover:p-1', child: const SizedBox()),
            const WDiv(className: 'plain', child: SizedBox()),
            const WDiv(className: 'p-1 large-text:p-3', child: SizedBox()),
            const WDiv(className: 'tile', child: SizedBox()),
            WBreakpoint(base: (_) => const SizedBox()),
          ],
        ),
        theme: WindThemeData(
          aliases: {'plain': 'p-4', 'tile': 'p-2 large-text:p-8'},
        ),
      );
      WindPerfCounters.enabled = true;
      WindPerfCounters.reset();

      notifier.value = const TextScaler.linear(1.5);
      await tester.pump();

      expect(WindPerfCounters.widgetBuilds, {'WDiv': 2});
    });

    testWidgets('leaves a className without the prefix its cache entry', (
      tester,
    ) async {
      late BuildContext context;
      final notifier = await pumpScaled(
        tester,
        Builder(
          builder: (inner) {
            context = inner;

            return const SizedBox();
          },
        ),
      );
      WindPerfCounters.enabled = true;
      WindParser.clearCache();

      WindParser.parse('p-4', context);
      WindParser.parse('p-4 large-text:p-8', context);
      expect(WindPerfCounters.cacheMisses, 2);

      notifier.value = const TextScaler.linear(1.5);
      await tester.pump();

      WindParser.parse('p-4', context);
      expect(WindPerfCounters.cacheMisses, 2);
      expect(WindPerfCounters.cacheHits, 1);
      final WindStyle large = WindParser.parse('p-4 large-text:p-8', context);
      expect(WindPerfCounters.cacheMisses, 3);
      expect(large.padding, const EdgeInsets.all(32));
      expect(
        WindParser.parseBlind(
          'p-4 large-text:p-8',
          context,
          states: const {},
        ).padding,
        const EdgeInsets.all(32),
      );
    });
  });

  group('WDiv large-text: with the other prefixes', () {
    testWidgets('states forces it on below the threshold', (tester) async {
      final notifier = await pumpScaled(
        tester,
        paddedBox(states: {'large-text'}),
      );
      expect(inset(tester), 32);

      notifier.value = const TextScaler.linear(1.5);
      await tester.pump();
      expect(inset(tester), 32);
    });

    testWidgets('a recipe carries it in its classes', (tester) async {
      final recipe = WindRecipe(
        base: 'p-2',
        variants: {
          'size': {'md': 'large-text:p-8'},
        },
        defaultVariants: {'size': 'md'},
      );
      final notifier = await pumpScaled(tester, paddedBox(className: recipe()));
      expect(inset(tester), 8);

      notifier.value = const TextScaler.linear(1.5);
      await tester.pump();
      expect(inset(tester), 32);
    });

    testWidgets('WDynamic and WText follow it', (tester) async {
      final notifier = await pumpScaled(
        tester,
        WDynamic(
          json: const {
            'type': 'WText',
            'props': {
              'text': 'Label',
              'className': 'text-base large-text:hidden',
            },
          },
        ),
      );
      expect(find.text('Label'), findsOneWidget);

      notifier.value = const TextScaler.linear(1.5);
      await tester.pump();
      expect(find.text('Label'), findsNothing);
    });

    testWidgets('is never reported as an unknown class', (tester) async {
      final List<String> logs = [];
      final DebugPrintCallback original = debugPrint;
      debugPrint = (String? message, {int? wrapWidth}) => logs.add('$message');
      try {
        final notifier = await pumpScaled(tester, paddedBox());
        notifier.value = const TextScaler.linear(1.5);
        await tester.pump();
      } finally {
        debugPrint = original;
      }

      expect(logs.where((log) => log.startsWith('Wind')), isEmpty);
    });
  });
}
