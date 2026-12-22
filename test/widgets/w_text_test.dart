import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:wind_kit/src/parser/wind_parser.dart';
import 'package:wind_kit/src/theme/wind_theme.dart';
import 'package:wind_kit/src/theme/wind_theme_data.dart';
import 'package:wind_kit/src/utils/wind_perf_counters.dart';
import 'package:wind_kit/src/widgets/w_text.dart';

void main() {
  group('WText inline foregroundColor', () {
    setUp(() {
      WindParser.clearCache();
    });

    testWidgets('applies foregroundColor to Text style when no text-* class', (
      tester,
    ) async {
      const color = Color(0xFF112233);
      await tester.pumpWidget(
        MaterialApp(
          home: WindTheme(
            data: WindThemeData(),
            child: const WText(
              'hello',
              className: 'text-lg',
              foregroundColor: color,
            ),
          ),
        ),
      );

      final text = tester.widget<Text>(find.text('hello'));
      expect(text.style?.color, color);
    });

    testWidgets('foregroundColor wins over text-* className', (tester) async {
      const override = Color(0xFFCC00CC);
      await tester.pumpWidget(
        MaterialApp(
          home: WindTheme(
            data: WindThemeData(),
            child: const WText(
              'hello',
              className: 'text-red-500',
              foregroundColor: override,
            ),
          ),
        ),
      );

      final text = tester.widget<Text>(find.text('hello'));
      expect(text.style?.color, override);
    });
  });

  group('WText visibility', () {
    setUp(() {
      WindParser.clearCache();
    });

    testWidgets('hidden className returns SizedBox.shrink', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: WindTheme(
            data: WindThemeData(),
            child: const WText('invisible text', className: 'hidden'),
          ),
        ),
      );

      expect(find.byType(SizedBox), findsOneWidget);
      expect(find.text('invisible text'), findsNothing);
    });
  });

  group('WText text transform', () {
    setUp(() {
      WindParser.clearCache();
    });

    testWidgets('lowercase className transforms text to lower case', (
      tester,
    ) async {
      await tester.pumpWidget(
        MaterialApp(
          home: WindTheme(
            data: WindThemeData(),
            child: const WText('HELLO WORLD', className: 'lowercase'),
          ),
        ),
      );

      expect(find.text('hello world'), findsOneWidget);
      expect(find.text('HELLO WORLD'), findsNothing);
    });

    testWidgets('normal-case className leaves text unchanged', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: WindTheme(
            data: WindThemeData(),
            child: const WText('Mixed Case Text', className: 'normal-case'),
          ),
        ),
      );

      expect(find.text('Mixed Case Text'), findsOneWidget);
    });
  });

  group('WText textStyle prop', () {
    setUp(() {
      WindParser.clearCache();
    });

    testWidgets('explicit textStyle merges with className styles', (
      tester,
    ) async {
      const explicitStyle = TextStyle(letterSpacing: 3.0);
      await tester.pumpWidget(
        MaterialApp(
          home: WindTheme(
            data: WindThemeData(),
            child: const WText(
              'styled',
              className: 'text-lg',
              textStyle: explicitStyle,
            ),
          ),
        ),
      );

      final text = tester.widget<Text>(find.text('styled'));
      expect(text.style?.letterSpacing, 3.0);
      expect(text.style?.fontSize, isNotNull);
    });
  });

  group('WText composition pipeline', () {
    setUp(() {
      WindParser.clearCache();
    });

    testWidgets('margin className wraps text in a Padding widget', (
      tester,
    ) async {
      await tester.pumpWidget(
        MaterialApp(
          home: WindTheme(
            data: WindThemeData(),
            child: const WText('margin test', className: 'm-4'),
          ),
        ),
      );

      final paddingFinder = find.ancestor(
        of: find.text('margin test'),
        matching: find.byType(Padding),
      );
      expect(paddingFinder, findsWidgets);
    });
  });

  group('WText percentage padding (#380)', () {
    setUp(() {
      WindParser.clearCache();
    });

    testWidgets('p-[10%] pads by a tenth of the incoming width', (
      tester,
    ) async {
      const Key box = Key('box');
      await tester.pumpWidget(
        MaterialApp(
          home: WindTheme(
            data: WindThemeData(),
            child: const Center(
              child: SizedBox(
                key: box,
                width: 400,
                child: WText('percent', className: 'p-[10%] pl-2'),
              ),
            ),
          ),
        ),
      );

      final Offset origin = tester.getTopLeft(find.byKey(box));
      expect(
        tester.getTopLeft(find.text('percent')) - origin,
        const Offset(8, 40),
      );
    });

    testWidgets('the margin is not taken out of the containing width', (
      tester,
    ) async {
      const Key box = Key('box');
      await tester.pumpWidget(
        MaterialApp(
          home: WindTheme(
            data: WindThemeData(),
            child: const Center(
              child: SizedBox(
                key: box,
                width: 400,
                child: WText('margin', className: 'm-[20px] p-[10%]'),
              ),
            ),
          ),
        ),
      );

      final Offset origin = tester.getTopLeft(find.byKey(box));
      expect(
        tester.getTopLeft(find.text('margin')) - origin,
        const Offset(60, 60),
      );
    });

    testWidgets('a parent narrower than the margin still measures its width', (
      tester,
    ) async {
      const Key box = Key('box');
      await tester.pumpWidget(
        MaterialApp(
          home: WindTheme(
            data: WindThemeData(),
            child: const Center(
              child: SizedBox(
                key: box,
                width: 30,
                child: WText('narrow', className: 'm-[20px] p-[10%]'),
              ),
            ),
          ),
        ),
      );

      final Offset origin = tester.getTopLeft(find.byKey(box));
      expect(
        tester.getTopLeft(find.text('narrow')) - origin,
        const Offset(23, 23),
      );
    });

    testWidgets('a relayout re-resolves the padding without counting it', (
      tester,
    ) async {
      WindPerfCounters.reset();
      WindPerfCounters.enabled = true;
      addTearDown(() {
        WindPerfCounters.enabled = false;
        WindPerfCounters.reset();
      });
      Widget app(double width) => MaterialApp(
        home: WindTheme(
          data: WindThemeData(),
          child: Align(
            alignment: Alignment.topLeft,
            child: SizedBox(
              width: width,
              child: const WText('relayout', className: 'pl-[10%]'),
            ),
          ),
        ),
      );

      await tester.pumpWidget(app(400));
      final Map<String, int> afterBuild = WindPerfCounters.wrapperEmissions;
      await tester.pumpWidget(app(200));

      expect(tester.getTopLeft(find.text('relayout')).dx, 20);
      expect(WindPerfCounters.wrapperEmissions, afterBuild);
    });

    testWidgets('a zero width keeps the text mounted', (tester) async {
      Widget app(double width) => MaterialApp(
        home: WindTheme(
          data: WindThemeData(),
          child: Align(
            alignment: Alignment.topLeft,
            child: SizedBox(
              width: width,
              child: const WText('zero', className: 'p-[5%]'),
            ),
          ),
        ),
      );

      await tester.pumpWidget(app(0));
      final Element before = tester.element(find.text('zero'));
      await tester.pumpWidget(app(100));

      expect(tester.element(find.text('zero')), same(before));
      expect(tester.getTopLeft(find.text('zero')), const Offset(5, 5));
    });

    testWidgets('an alias holding a percentage keeps the text mounted', (
      tester,
    ) async {
      Widget app(double screenWidth) => MaterialApp(
        home: MediaQuery(
          data: MediaQueryData(size: Size(screenWidth, 600)),
          child: WindTheme(
            data: WindThemeData(aliases: const {'safe': 'p-[10%]'}),
            child: const Center(
              child: SizedBox(
                width: 400,
                child: WText('alias', className: 'p-2 md:safe'),
              ),
            ),
          ),
        ),
      );

      await tester.pumpWidget(app(600));
      final RenderObject before = tester.renderObject(find.text('alias'));

      await tester.pumpWidget(app(1000));

      expect(tester.renderObject(find.text('alias')), same(before));
    });

    testWidgets('a className-less WText takes no theme dependency', (
      tester,
    ) async {
      WindPerfCounters.enabled = true;
      addTearDown(() {
        WindPerfCounters.enabled = false;
        WindPerfCounters.reset();
      });
      Widget app(Brightness brightness) => MaterialApp(
        home: WindTheme(
          data: WindThemeData(brightness: brightness),
          child: const WText('plain'),
        ),
      );

      await tester.pumpWidget(app(Brightness.light));
      final int builds = WindPerfCounters.wTextBuilds;

      await tester.pumpWidget(app(Brightness.dark));

      expect(WindPerfCounters.wTextBuilds, builds);
    });

    testWidgets('a dark: flip to a percentage keeps the text mounted', (
      tester,
    ) async {
      Widget app(Brightness brightness) => MaterialApp(
        home: WindTheme(
          data: WindThemeData(brightness: brightness),
          child: const Center(
            child: SizedBox(
              width: 400,
              child: WText('flip', className: 'p-2 dark:p-[10%]'),
            ),
          ),
        ),
      );

      await tester.pumpWidget(app(Brightness.light));
      final RenderObject before = tester.renderObject(find.text('flip'));

      await tester.pumpWidget(app(Brightness.dark));

      expect(tester.renderObject(find.text('flip')), same(before));
    });

    testWidgets('an unbounded width resolves against the screen width', (
      tester,
    ) async {
      await tester.pumpWidget(
        MaterialApp(
          home: WindTheme(
            data: WindThemeData(),
            child: const Row(children: [WText('row', className: 'pl-[10%]')]),
          ),
        ),
      );

      final double screenWidth =
          tester.view.physicalSize.width / tester.view.devicePixelRatio;
      expect(tester.getTopLeft(find.text('row')).dx, screenWidth * 0.1);
    });

    testWidgets('a padding with no percentage adds no LayoutBuilder', (
      tester,
    ) async {
      await tester.pumpWidget(
        MaterialApp(
          home: WindTheme(
            data: WindThemeData(),
            child: const WText('plain', className: 'p-4'),
          ),
        ),
      );

      expect(
        find.ancestor(
          of: find.text('plain'),
          matching: find.byType(LayoutBuilder),
        ),
        findsNothing,
      );
    });
  });

  group('WText semanticsLabel', () {
    setUp(() {
      WindParser.clearCache();
    });

    Future<void> pumpText(WidgetTester tester, WText text) {
      return tester.pumpWidget(
        MaterialApp(
          home: WindTheme(data: WindThemeData(), child: text),
        ),
      );
    }

    testWidgets('replaces the spoken text of a Text (#325)', (tester) async {
      final SemanticsHandle handle = tester.ensureSemantics();
      try {
        await pumpText(
          tester,
          const WText('3 min', semanticsLabel: '3 minutes'),
        );

        expect(find.bySemanticsLabel('3 minutes'), findsOneWidget);
        expect(find.bySemanticsLabel('3 min'), findsNothing);
      } finally {
        handle.dispose();
      }
    });

    testWidgets('replaces the spoken text of a SelectableText (#325)', (
      tester,
    ) async {
      final SemanticsHandle handle = tester.ensureSemantics();
      try {
        await pumpText(
          tester,
          const WText('3 min', selectable: true, semanticsLabel: '3 minutes'),
        );

        expect(find.bySemanticsLabel('3 minutes'), findsOneWidget);
        expect(find.bySemanticsLabel('3 min'), findsNothing);
      } finally {
        handle.dispose();
      }
    });

    testWidgets('speaks the text itself without a semanticsLabel (#325)', (
      tester,
    ) async {
      final SemanticsHandle handle = tester.ensureSemantics();
      try {
        await pumpText(tester, const WText('3 min'));

        expect(find.bySemanticsLabel('3 min'), findsOneWidget);
      } finally {
        handle.dispose();
      }
    });

    testWidgets('publishes no label node for a hidden WText (#325)', (
      tester,
    ) async {
      final SemanticsHandle handle = tester.ensureSemantics();
      try {
        await pumpText(
          tester,
          const WText(
            '3 min',
            className: 'hidden',
            semanticsLabel: '3 minutes',
          ),
        );

        expect(find.bySemanticsLabel('3 minutes'), findsNothing);
        expect(find.byType(SizedBox), findsOneWidget);
      } finally {
        handle.dispose();
      }
    });
  });
}
