import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:wind_kit/wind_kit.dart';

Widget wrapWithTheme(Widget child, {Brightness brightness = Brightness.light}) {
  return MaterialApp(
    home: WindTheme(
      data: WindThemeData(brightness: brightness),
      child: child,
    ),
  );
}

/// The `fontFeatures` of the [Text] a [WText] renders.
List<FontFeature>? featuresOf(WidgetTester tester) {
  return tester.widget<Text>(find.byType(Text)).style?.fontFeatures;
}

void main() {
  setUp(WindParser.clearCache);

  group('WText font-variant-numeric (#378)', () {
    testWidgets('tabular-nums draws tabular figures', (tester) async {
      await tester.pumpWidget(
        wrapWithTheme(const WText('12:05', className: 'tabular-nums')),
      );

      expect(featuresOf(tester), [const FontFeature.tabularFigures()]);
    });

    testWidgets('two tokens combine', (tester) async {
      await tester.pumpWidget(
        wrapWithTheme(
          const WText('0O', className: 'tabular-nums slashed-zero'),
        ),
      );

      expect(
        featuresOf(tester),
        unorderedEquals([
          const FontFeature.tabularFigures(),
          const FontFeature.slashedZero(),
        ]),
      );
    });

    testWidgets('normal-nums clears the tokens before it', (tester) async {
      await tester.pumpWidget(
        wrapWithTheme(
          const WText('12:05', className: 'tabular-nums normal-nums'),
        ),
      );

      expect(featuresOf(tester), isEmpty);
    });

    testWidgets('a base style feature merges with the token', (tester) async {
      await tester.pumpWidget(
        wrapWithTheme(
          const WText(
            '12:05',
            className: 'tabular-nums',
            style: WindStyle(fontFeatures: [FontFeature('ss01')]),
          ),
        ),
      );

      expect(featuresOf(tester), [
        const FontFeature('ss01'),
        const FontFeature.tabularFigures(),
      ]);
    });

    testWidgets('dark:tabular-nums applies in dark mode only', (tester) async {
      await tester.pumpWidget(
        wrapWithTheme(const WText('12:05', className: 'dark:tabular-nums')),
      );
      expect(featuresOf(tester), isNull);

      WindParser.clearCache();
      await tester.pumpWidget(
        wrapWithTheme(
          const WText('12:05', className: 'dark:tabular-nums'),
          brightness: Brightness.dark,
        ),
      );
      expect(featuresOf(tester), [const FontFeature.tabularFigures()]);
    });

    testWidgets('md:tabular-nums follows the breakpoint', (tester) async {
      tester.view.physicalSize = const Size(600, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(
        wrapWithTheme(const WText('12:05', className: 'md:tabular-nums')),
      );
      expect(featuresOf(tester), isNull);

      tester.view.physicalSize = const Size(1000, 800);
      await tester.pump();
      expect(featuresOf(tester), [const FontFeature.tabularFigures()]);
    });

    testWidgets('a WDiv hands the features down to its text', (tester) async {
      await tester.pumpWidget(
        wrapWithTheme(
          const WDiv(className: 'tabular-nums', child: WText('12:05')),
        ),
      );

      final TextStyle style = DefaultTextStyle.of(
        tester.element(find.byType(Text)),
      ).style;
      expect(style.fontFeatures, [const FontFeature.tabularFigures()]);
    });
  });

  group('WText font features compose with the inherited and explicit ones', () {
    testWidgets('slashed-zero inside a tabular-nums WDiv keeps both', (
      tester,
    ) async {
      await tester.pumpWidget(
        wrapWithTheme(
          const WDiv(
            className: 'tabular-nums',
            child: WText('0', className: 'slashed-zero'),
          ),
        ),
      );

      expect(
        featuresOf(tester),
        unorderedEquals([
          const FontFeature.tabularFigures(),
          const FontFeature.slashedZero(),
        ]),
      );
    });

    testWidgets('a nested WDiv keeps the features of its ancestor', (
      tester,
    ) async {
      await tester.pumpWidget(
        wrapWithTheme(
          const WDiv(
            className: 'tabular-nums',
            child: WDiv(className: 'slashed-zero', child: WText('0')),
          ),
        ),
      );

      final TextStyle style = DefaultTextStyle.of(
        tester.element(find.byType(Text)),
      ).style;
      expect(
        style.fontFeatures,
        unorderedEquals([
          const FontFeature.tabularFigures(),
          const FontFeature.slashedZero(),
        ]),
      );
    });

    testWidgets('a nested token replaces the inherited feature of its group', (
      tester,
    ) async {
      await tester.pumpWidget(
        wrapWithTheme(
          const WDiv(
            className: 'tabular-nums',
            child: WText('0', className: 'proportional-nums'),
          ),
        ),
      );

      expect(featuresOf(tester), [const FontFeature.proportionalFigures()]);
    });

    testWidgets('normal-nums keeps an inherited unrelated feature', (
      tester,
    ) async {
      await tester.pumpWidget(
        wrapWithTheme(
          const DefaultTextStyle(
            style: TextStyle(
              fontFeatures: [FontFeature('ss01'), FontFeature.tabularFigures()],
            ),
            child: WText('0', className: 'normal-nums'),
          ),
        ),
      );

      expect(featuresOf(tester), [const FontFeature('ss01')]);
    });

    testWidgets('a textStyle with its own features keeps the className ones', (
      tester,
    ) async {
      await tester.pumpWidget(
        wrapWithTheme(
          const WText(
            '12:05',
            className: 'tabular-nums',
            textStyle: TextStyle(fontFeatures: [FontFeature('ss02')]),
          ),
        ),
      );

      expect(
        featuresOf(tester),
        unorderedEquals([
          const FontFeature.tabularFigures(),
          const FontFeature('ss02'),
        ]),
      );
    });

    testWidgets('a textStyle feature replaces the className one of its tag', (
      tester,
    ) async {
      await tester.pumpWidget(
        wrapWithTheme(
          const WText(
            '12:05',
            className: 'tabular-nums',
            textStyle: TextStyle(fontFeatures: [FontFeature.disable('tnum')]),
          ),
        ),
      );

      expect(featuresOf(tester), [const FontFeature.disable('tnum')]);
    });

    testWidgets(
      'a textStyle feature composes with inherited ones without a numeric class',
      (tester) async {
        await tester.pumpWidget(
          wrapWithTheme(
            const WDiv(
              className: 'tabular-nums',
              child: WText(
                '12:05',
                textStyle: TextStyle(fontFeatures: [FontFeature('ss02')]),
              ),
            ),
          ),
        );

        expect(
          featuresOf(tester),
          unorderedEquals([
            const FontFeature.tabularFigures(),
            const FontFeature('ss02'),
          ]),
        );
      },
    );

    testWidgets('a textStyle with inherit: false keeps only its own features', (
      tester,
    ) async {
      await tester.pumpWidget(
        wrapWithTheme(
          const WDiv(
            className: 'tabular-nums',
            child: WText(
              '12:05',
              textStyle: TextStyle(
                inherit: false,
                fontFeatures: [FontFeature('ss02')],
              ),
            ),
          ),
        ),
      );

      expect(featuresOf(tester), [const FontFeature('ss02')]);
    });

    testWidgets('a placeholder composes its features with the input ones', (
      tester,
    ) async {
      await tester.pumpWidget(
        wrapWithTheme(
          const WInput(
            placeholder: '0000',
            className: 'tabular-nums',
            placeholderClassName: 'slashed-zero',
          ),
        ),
      );

      expect(
        tester.widget<Text>(find.text('0000')).style?.fontFeatures,
        unorderedEquals([
          const FontFeature.tabularFigures(),
          const FontFeature.slashedZero(),
        ]),
      );
    });
  });
}
