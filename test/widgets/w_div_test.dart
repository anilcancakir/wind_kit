import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:wind_kit/src/parser/wind_parser.dart';
import 'package:wind_kit/src/theme/defaults/colors.dart' as default_colors;
import 'package:wind_kit/src/theme/wind_theme.dart';
import 'package:wind_kit/src/theme/wind_theme_data.dart';
import 'package:wind_kit/src/widgets/w_anchor.dart';
import 'package:wind_kit/src/widgets/w_div.dart';
import 'package:wind_kit/src/widgets/w_input.dart';

void main() {
  // File-scope, because the per-group resets below do not cover every
  // test here and the parser cache survives between them.
  setUp(WindParser.clearCache);

  group('WDiv Composition Tests', () {
    testWidgets('renders Padding widget when p-4 is used', (tester) async {
      // Arrange
      const testKey = Key('test-wdiv');
      await tester.pumpWidget(
        MaterialApp(
          home: WindTheme(
            data: WindThemeData(),
            child: WDiv(
              key: testKey,
              className: 'p-4',
              child: const Text('Test'),
            ),
          ),
        ),
      );

      // Assert
      final wDivFinder = find.byKey(testKey);
      expect(wDivFinder, findsOneWidget);

      // Additional check to ensure Padding is applied
      final paddingFinder = find.descendant(
        of: wDivFinder,
        matching: find.byWidgetPredicate((widget) {
          if (widget is Padding) {
            return widget.padding == const EdgeInsets.all(16.0);
          }
          return false;
        }),
      );

      expect(paddingFinder, findsOneWidget);
    });

    testWidgets('renders Row when flex class is present', (tester) async {
      // Arrange
      await tester.pumpWidget(
        MaterialApp(
          home: WindTheme(
            data: WindThemeData(),
            child: const WDiv(
              className: 'flex',
              children: [Text('A'), Text('B')],
            ),
          ),
        ),
      );

      // Assert
      expect(find.byType(Row), findsOneWidget);
      expect(find.byType(Column), findsNothing);
    });

    testWidgets('renders Expanded when flex-1 is used on child', (
      tester,
    ) async {
      // Arrange
      await tester.pumpWidget(
        MaterialApp(
          home: WindTheme(
            data: WindThemeData(),
            child: const Column(
              children: [
                WDiv(className: 'flex-1', child: Text('Expanded Item')),
              ],
            ),
          ),
        ),
      );

      // Assert
      final expandedFinder = find.byType(Expanded);
      expect(expandedFinder, findsOneWidget);

      final Expanded expanded = tester.widget(expandedFinder);
      expect(expanded.flex, 1);
    });
  });

  testWidgets('renders Margin using Padding widget when m-4 is used', (
    tester,
  ) async {
    const testKey = Key('test-wdiv-margin');
    await tester.pumpWidget(
      MaterialApp(
        home: WindTheme(
          data: WindThemeData(),
          child: WDiv(
            key: testKey,
            className: 'm-4', // Margin adds outer padding
            child: const Text('Margin Test'),
          ),
        ),
      ),
    );

    // Assert
    final wDivFinder = find.byKey(testKey);

    // WDiv internally uses Padding for margin.
    // Since we only have 'm-4' and no 'p-', we expect exactly one Padding.
    final paddingFinder = find.descendant(
      of: wDivFinder,
      matching: find.byWidgetPredicate((widget) {
        if (widget is Padding) {
          return widget.padding == const EdgeInsets.all(16.0);
        }
        return false;
      }),
    );

    expect(paddingFinder, findsOneWidget);
  });

  testWidgets('renders a decorated box when bg-red-500 is used', (
    tester,
  ) async {
    const testKey = Key('test-wdiv-bg');
    await tester.pumpWidget(
      MaterialApp(
        home: WindTheme(
          data: WindThemeData(),
          child: WDiv(
            key: testKey,
            className: 'bg-red-500',
            child: const Text('Background Test'),
          ),
        ),
      ),
    );

    // Assert
    // Look for the DecoratedBox carrying a red BoxDecoration. WDiv builds its
    // box from primitives, so there is no Container around it.
    final containerFinder = find.descendant(
      of: find.byKey(testKey),
      matching: find.byWidgetPredicate((widget) {
        if (widget is DecoratedBox && widget.decoration is BoxDecoration) {
          final decoration = widget.decoration as BoxDecoration;
          return decoration.color == default_colors.colors['red']![500];
        }
        return false;
      }),
    );

    expect(containerFinder, findsOneWidget);
  });

  testWidgets('renders Wrap-based grid when grid class is present', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: WindTheme(
          data: WindThemeData(),
          child: WDiv(
            className: 'grid grid-cols-3',
            children: List.generate(6, (i) => Text('Item $i')),
          ),
        ),
      ),
    );

    // Grid now uses Wrap for flexible item heights (Tailwind-like behavior)
    expect(find.byType(Wrap), findsOneWidget);
    // Ensure it's not a Row or Column
    expect(find.byType(Row), findsNothing);
    expect(find.byType(Column), findsNothing);
  });

  testWidgets('hides content when hidden class is present', (tester) async {
    const testKey = Key('test-wdiv-hidden');
    await tester.pumpWidget(
      MaterialApp(
        home: WindTheme(
          data: WindThemeData(),
          child: Column(
            children: [
              const Text('Visible Before'),
              WDiv(
                key: testKey,
                className: 'hidden', // Should return SizedBox.shrink()
                child: const Text('You cannot see me'),
              ),
              const Text('Visible After'),
            ],
          ),
        ),
      ),
    );

    // Assert
    // The text inside WDiv should NOT be found in the tree
    expect(find.text('You cannot see me'), findsNothing);
    expect(find.text('Visible Before'), findsOneWidget);

    // Verify SizedBox.shrink() usage (it has size 0)
    final wDivFinder = find.byKey(testKey);
    final size = tester.getSize(wDivFinder);
    expect(size, Size.zero);
  });

  testWidgets('gap-4 puts 16 logical px between flex children', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: WindTheme(
          data: WindThemeData(),
          child: const WDiv(
            className: 'flex gap-4', // gap-4 = 16px
            children: [Text('A'), Text('B')],
          ),
        ),
      ),
    );

    // Asserted as a DISTANCE rather than as a widget in the children list.
    // The gap used to be an injected `SizedBox` child and is now
    // `Flex.spacing`, and a test that names the mechanism goes red on a change
    // that moves nothing on screen. What `gap-4` promises is 16 logical px
    // between children; that is what is checked.
    final Row rowWidget = tester.widget(find.byType(Row));
    expect(rowWidget.children.length, 2, reason: 'the gap is not a child');
    expect(rowWidget.spacing, 16.0);

    expect(
      tester.getTopLeft(find.text('B')).dx -
          tester.getTopRight(find.text('A')).dx,
      16.0,
    );
  });

  testWidgets('w-full works inside scroll view (overflow-y-auto)', (
    tester,
  ) async {
    // This tests that w-full works inside a vertical scroll view
    // Note: h-full cannot work in unbounded scroll - use fixed height instead
    await tester.pumpWidget(
      MaterialApp(
        home: WindTheme(
          data: WindThemeData(),
          child: const SizedBox(
            width: 400,
            height: 600,
            child: WDiv(
              className: 'w-full h-full overflow-y-auto',
              child: WDiv(
                className: 'w-full h-64 flex items-center justify-center',
                child: Text('Centered'),
              ),
            ),
          ),
        ),
      ),
    );

    // Should not throw any errors and render successfully
    expect(find.text('Centered'), findsOneWidget);

    // Verify we have SingleChildScrollView (from overflow-y-auto)
    expect(find.byType(SingleChildScrollView), findsOneWidget);
  });

  group('WDiv inline backgroundColor', () {
    setUp(() {
      WindParser.clearCache();
    });

    testWidgets('paints the box color when backgroundColor is provided '
        'without any bg-* className', (tester) async {
      const color = Color(0xFF123456);
      const testKey = Key('bg-only');
      await tester.pumpWidget(
        MaterialApp(
          home: WindTheme(
            data: WindThemeData(),
            child: const WDiv(
              key: testKey,
              className: 'w-10 h-10',
              backgroundColor: color,
            ),
          ),
        ),
      );

      final containerFinder = find.descendant(
        of: find.byKey(testKey),
        matching: find.byWidgetPredicate((widget) {
          if (widget is! DecoratedBox) return false;
          final decoration = widget.decoration;
          return decoration is BoxDecoration && decoration.color == color;
        }),
      );
      expect(containerFinder, findsOneWidget);
    });

    testWidgets('inline backgroundColor wins over bg-* className', (
      tester,
    ) async {
      const override = Color(0xFFABCDEF);
      const testKey = Key('bg-override');
      await tester.pumpWidget(
        MaterialApp(
          home: WindTheme(
            data: WindThemeData(),
            child: const WDiv(
              key: testKey,
              className: 'w-10 h-10 bg-red-500',
              backgroundColor: override,
            ),
          ),
        ),
      );

      final containerFinder = find.descendant(
        of: find.byKey(testKey),
        matching: find.byWidgetPredicate((widget) {
          if (widget is! DecoratedBox) return false;
          final decoration = widget.decoration;
          return decoration is BoxDecoration && decoration.color == override;
        }),
      );
      expect(containerFinder, findsOneWidget);
    });

    testWidgets(
      'inline backgroundColor clears className gradient so solid color '
      'is not painted over',
      (tester) async {
        const override = Color(0xFF00AA00);
        const testKey = Key('bg-vs-gradient');
        await tester.pumpWidget(
          MaterialApp(
            home: WindTheme(
              data: WindThemeData(),
              child: const WDiv(
                key: testKey,
                className:
                    'w-10 h-10 bg-gradient-to-r from-red-500 to-blue-500',
                backgroundColor: override,
              ),
            ),
          ),
        );

        final box = tester.widget<DecoratedBox>(
          find.descendant(
            of: find.byKey(testKey),
            matching: find.byType(DecoratedBox),
          ),
        );
        final decoration = box.decoration as BoxDecoration;
        expect(decoration.color, override);
        expect(decoration.gradient, isNull);
        expect(decoration.image, isNull);
      },
    );

    testWidgets('parser cache entry is shared across WDivs with different '
        'backgroundColor but identical className', (tester) async {
      WindParser.clearCache();
      const sameClass = 'w-8 h-8 rounded-md';

      await tester.pumpWidget(
        MaterialApp(
          home: WindTheme(
            data: WindThemeData(),
            child: const Column(
              children: [
                WDiv(className: sameClass, backgroundColor: Color(0xFF111111)),
                WDiv(className: sameClass, backgroundColor: Color(0xFF222222)),
              ],
            ),
          ),
        ),
      );

      // Two WDivs parsed the same className; only one cache entry should exist.
      expect(WindParser.cacheSize, 1);
    });
  });

  group('WDiv letter spacing', () {
    double? renderedLetterSpacing(WidgetTester tester, String text) {
      return tester
          .renderObject<RenderParagraph>(find.text(text))
          .text
          .style
          ?.letterSpacing;
    }

    testWidgets('publishes em tracking resolved at its own text size', (
      tester,
    ) async {
      await tester.pumpWidget(
        MaterialApp(
          home: WindTheme(
            data: WindThemeData(),
            child: WDiv(
              className: 'text-sm tracking-wide',
              child: const Text('Row'),
            ),
          ),
        ),
      );

      expect(renderedLetterSpacing(tester, 'Row'), closeTo(0.35, 1e-9));
    });

    testWidgets('publishes em tracking resolved at the inherited text size', (
      tester,
    ) async {
      await tester.pumpWidget(
        MaterialApp(
          home: WindTheme(
            data: WindThemeData(),
            child: DefaultTextStyle(
              style: const TextStyle(fontSize: 20),
              child: WDiv(
                className: 'tracking-wide',
                child: const Text('Cell'),
              ),
            ),
          ),
        ),
      );

      expect(renderedLetterSpacing(tester, 'Cell'), closeTo(0.5, 1e-9));
    });
  });

  group('WDiv ring', () {
    /// The ring's stroke, or null when the div paints none: the outline is a
    /// foreground border over the box.
    BorderSide? paintedRing(WidgetTester tester) {
      return tester
          .widgetList<DecoratedBox>(
            find.descendant(
              of: find.byType(WDiv),
              matching: find.byWidgetPredicate(
                (Widget widget) =>
                    widget is DecoratedBox &&
                    widget.position == DecorationPosition.foreground,
              ),
            ),
          )
          .map((DecoratedBox box) => (box.decoration as BoxDecoration).border)
          .whereType<Border>()
          .firstOrNull
          ?.top;
    }

    Widget themed(Widget child) {
      return MaterialApp(
        home: WindTheme(
          data: WindThemeData(),
          child: Center(child: child),
        ),
      );
    }

    testWidgets('paints no ring for a modifier without a width', (
      tester,
    ) async {
      for (final String className in [
        'ring-inset',
        'ring-offset-2',
        'ring-red-500',
        'ring-[#ff0000]',
      ]) {
        await tester.pumpWidget(
          themed(WDiv(className: '$className w-10 h-10')),
        );

        expect(paintedRing(tester), isNull, reason: className);
      }
    });

    testWidgets('a selected: inset moves the focus ring inside, no more', (
      tester,
    ) async {
      final FocusNode node = FocusNode();
      addTearDown(node.dispose);

      await tester.pumpWidget(
        themed(
          WDiv(
            className: 'focus:ring-2 focus:ring-black selected:ring-inset',
            states: const {'selected'},
            child: Focus(
              focusNode: node,
              child: const SizedBox(width: 40, height: 40),
            ),
          ),
        ),
      );

      expect(paintedRing(tester), isNull);

      node.requestFocus();
      await tester.pumpAndSettle();

      final BorderSide ring = paintedRing(tester)!;
      expect(ring.width, 2.0);
      expect(ring.color, const Color(0xFF000000));
      expect(ring.strokeAlign, BorderSide.strokeAlignInside);
    });

    testWidgets('a focus: width carries a dark:focus: colour', (tester) async {
      final FocusNode node = FocusNode();
      addTearDown(node.dispose);

      await tester.pumpWidget(
        MaterialApp(
          home: WindTheme(
            data: WindThemeData(
              brightness: Brightness.dark,
              syncWithSystem: false,
            ),
            child: Center(
              child: WDiv(
                className:
                    'focus:ring-2 focus:ring-black dark:focus:ring-white',
                child: Focus(
                  focusNode: node,
                  child: const SizedBox(width: 40, height: 40),
                ),
              ),
            ),
          ),
        ),
      );

      expect(paintedRing(tester), isNull);

      node.requestFocus();
      await tester.pumpAndSettle();

      final BorderSide ring = paintedRing(tester)!;
      expect(ring.width, 2.0);
      expect(ring.color, const Color(0xFFFFFFFF));
    });
  });

  group('WDiv focus lift', () {
    Future<FocusNode> pumpLiftable(
      WidgetTester tester, {
      required WindThemeData theme,
      required String className,
    }) async {
      final FocusNode node = FocusNode();
      addTearDown(node.dispose);

      await tester.pumpWidget(
        MaterialApp(
          home: WindTheme(
            data: theme,
            child: Center(
              child: WDiv(
                className: className,
                child: Focus(
                  focusNode: node,
                  child: const SizedBox(width: 40, height: 40),
                ),
              ),
            ),
          ),
        ),
      );

      return node;
    }

    Finder liftTransform() {
      return find.descendant(
        of: find.byType(WDiv),
        matching: find.byType(Transform),
      );
    }

    double liftScale(WidgetTester tester) {
      return tester
          .widget<Transform>(liftTransform())
          .transform
          .getMaxScaleOnAxis();
    }

    testWidgets('scales a focused focus: div by the theme focusScale', (
      tester,
    ) async {
      final FocusNode node = await pumpLiftable(
        tester,
        theme: WindThemeData(focusScale: 1.05),
        className: 'focus:ring-2',
      );

      expect(liftScale(tester), closeTo(1.0, 1e-9));

      node.requestFocus();
      await tester.pumpAndSettle();

      expect(liftScale(tester), closeTo(1.05, 1e-9));

      node.unfocus();
      await tester.pumpAndSettle();

      expect(liftScale(tester), closeTo(1.0, 1e-9));
    });

    testWidgets('animates the lift over the transition duration', (
      tester,
    ) async {
      final FocusNode node = await pumpLiftable(
        tester,
        theme: WindThemeData(focusScale: 1.05),
        className: 'focus:ring-2 duration-200',
      );

      node.requestFocus();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));

      expect(liftScale(tester), greaterThan(1.0));
      expect(liftScale(tester), lessThan(1.05));

      await tester.pump(const Duration(milliseconds: 200));

      expect(liftScale(tester), closeTo(1.05, 1e-9));
    });

    testWidgets('adds no transform at the default focusScale', (tester) async {
      final FocusNode node = await pumpLiftable(
        tester,
        theme: WindThemeData(),
        className: 'focus:ring-2',
      );

      node.requestFocus();
      await tester.pump();

      expect(liftTransform(), findsNothing);
    });

    testWidgets('never lifts a div whose ring is inset', (tester) async {
      final FocusNode node = await pumpLiftable(
        tester,
        theme: WindThemeData(focusScale: 1.05),
        className: 'focus:ring-2 focus:ring-inset',
      );

      node.requestFocus();
      await tester.pump();

      expect(liftTransform(), findsNothing);
    });

    testWidgets('an inset ring from an alias keeps the div down too', (
      tester,
    ) async {
      final FocusNode node = await pumpLiftable(
        tester,
        theme: WindThemeData(
          focusScale: 1.05,
          aliases: const {'inset-ring': 'ring-inset'},
        ),
        className: 'focus:ring-2 focus:inset-ring',
      );

      node.requestFocus();
      await tester.pump();

      expect(find.byType(AnimatedScale), findsNothing);
    });

    testWidgets('an inset ring only in dark mode still lifts in light', (
      tester,
    ) async {
      final FocusNode node = await pumpLiftable(
        tester,
        theme: WindThemeData(
          focusScale: 1.05,
          brightness: Brightness.light,
          syncWithSystem: false,
        ),
        className: 'focus:ring-2 dark:focus:ring-inset',
      );

      node.requestFocus();
      await tester.pumpAndSettle();

      expect(liftScale(tester), closeTo(1.05, 1e-9));
    });

    testWidgets('never lifts a div without a focus: class', (tester) async {
      final FocusNode node = await pumpLiftable(
        tester,
        theme: WindThemeData(focusScale: 1.05),
        className: 'hover:bg-gray-100 dark:hover:bg-gray-800',
      );

      node.requestFocus();
      await tester.pump();

      expect(liftTransform(), findsNothing);
    });

    testWidgets('lifts only the outermost focus: div of nested ones', (
      tester,
    ) async {
      final FocusNode node = FocusNode();
      addTearDown(node.dispose);

      Widget nested(String outer) {
        return MaterialApp(
          home: WindTheme(
            data: WindThemeData(focusScale: 1.05),
            child: Center(
              child: WDiv(
                className: outer,
                child: WDiv(
                  className: 'focus:ring-1',
                  child: Focus(
                    focusNode: node,
                    child: const SizedBox(width: 40, height: 40),
                  ),
                ),
              ),
            ),
          ),
        );
      }

      await tester.pumpWidget(nested('focus:ring-2'));

      node.requestFocus();
      await tester.pumpAndSettle();

      final Finder lifts = find.byType(AnimatedScale);

      expect(lifts, findsOneWidget);
      expect(tester.widget<AnimatedScale>(lifts).scale, 1.05);

      // A parent rebuild hands the outer div a new claim; the nested div
      // still takes no lift of its own.
      await tester.pumpWidget(nested('focus:ring-2 p-1'));
      await tester.pumpAndSettle();

      expect(lifts, findsOneWidget);
      expect(tester.widget<AnimatedScale>(lifts).scale, 1.05);
    });

    testWidgets('a focus: div inside an inset-ring div does not lift either', (
      tester,
    ) async {
      final FocusNode node = FocusNode();
      addTearDown(node.dispose);

      await tester.pumpWidget(
        MaterialApp(
          home: WindTheme(
            data: WindThemeData(focusScale: 1.05),
            child: Center(
              child: WDiv(
                className: 'focus:ring-2 focus:ring-inset',
                child: WDiv(
                  className: 'text-gray-400 focus:text-white',
                  child: Focus(
                    focusNode: node,
                    child: const SizedBox(width: 40, height: 40),
                  ),
                ),
              ),
            ),
          ),
        ),
      );

      node.requestFocus();
      await tester.pumpAndSettle();

      expect(find.byType(AnimatedScale), findsNothing);
    });
  });

  group('WDiv tv: prefix', () {
    Future<FocusNode> pumpWith(
      WidgetTester tester, {
      required bool television,
      required String className,
    }) async {
      final FocusNode node = FocusNode();
      addTearDown(node.dispose);

      await tester.pumpWidget(
        MaterialApp(
          home: WindTheme(
            data: WindThemeData(television: television),
            child: WDiv(
              className: className,
              child: Focus(
                focusNode: node,
                child: const SizedBox(width: 40, height: 40),
              ),
            ),
          ),
        ),
      );

      return node;
    }

    EdgeInsetsGeometry divPadding(WidgetTester tester) {
      return tester
          .widget<Padding>(
            find.descendant(
              of: find.byType(WDiv),
              matching: find.byType(Padding),
            ),
          )
          .padding;
    }

    testWidgets('pads differently on a television, with no stale cache', (
      tester,
    ) async {
      // No clearCache between the two pumps: the key has to tell them apart.
      await pumpWith(tester, television: false, className: 'p-2 tv:p-8');
      expect(divPadding(tester), const EdgeInsets.all(8));

      await pumpWith(tester, television: true, className: 'p-2 tv:p-8');
      expect(divPadding(tester), const EdgeInsets.all(32));

      await pumpWith(tester, television: false, className: 'p-2 tv:p-8');
      expect(divPadding(tester), const EdgeInsets.all(8));
    });

    testWidgets('tv:focus: applies only to a focused div on a television', (
      tester,
    ) async {
      FocusNode node = await pumpWith(
        tester,
        television: false,
        className: 'p-2 tv:focus:p-8',
      );
      node.requestFocus();
      await tester.pumpAndSettle();
      expect(divPadding(tester), const EdgeInsets.all(8));

      // Unmount so the first tree's focus state does not carry over.
      await tester.pumpWidget(const SizedBox());
      node = await pumpWith(
        tester,
        television: true,
        className: 'p-2 tv:focus:p-8',
      );
      expect(divPadding(tester), const EdgeInsets.all(8));

      node.requestFocus();
      await tester.pumpAndSettle();
      expect(divPadding(tester), const EdgeInsets.all(32));
    });

    // The gestureless div under test carries nothing to focus but its own
    // `focus:` class, so it is a traversal stop only while that class is live.
    Future<FocusNode> pumpBeforeControl(
      WidgetTester tester, {
      required bool television,
      double focusScale = 1.0,
      Set<String>? states,
      Map<String, int>? screens,
    }) async {
      final FocusNode next = FocusNode();
      addTearDown(next.dispose);

      await tester.pumpWidget(
        MaterialApp(
          home: WindTheme(
            data: WindThemeData(
              television: television,
              focusScale: focusScale,
              screens: screens,
            ),
            child: Column(
              children: [
                WDiv(
                  className: 'p-4 tv:p-10 ring-0 tv:focus:ring-4',
                  states: states,
                  child: const SizedBox(width: 40, height: 40),
                ),
                Focus(
                  focusNode: next,
                  child: const SizedBox(width: 40, height: 40),
                ),
              ],
            ),
          ),
        ),
      );

      return next;
    }

    testWidgets('a tv:focus: div is not a Tab stop off the television', (
      tester,
    ) async {
      final FocusNode next = await pumpBeforeControl(tester, television: false);

      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pump();

      expect(next.hasPrimaryFocus, isTrue);
    });

    testWidgets('a tv:focus: div is a Tab stop on the television', (
      tester,
    ) async {
      final FocusNode next = await pumpBeforeControl(tester, television: true);

      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pump();

      expect(next.hasFocus, isFalse);

      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pump();

      expect(next.hasPrimaryFocus, isTrue);
    });

    testWidgets('a tv state keeps the div a Tab stop off the television', (
      tester,
    ) async {
      final FocusNode next = await pumpBeforeControl(
        tester,
        television: false,
        states: {'tv'},
      );

      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pump();

      expect(next.hasFocus, isFalse);
    });

    testWidgets(
      'a tv:focus: div never claims the focus lift off the television',
      (tester) async {
        await pumpBeforeControl(tester, television: false, focusScale: 1.05);

        expect(find.byType(AnimatedScale), findsNothing);
      },
    );

    testWidgets('a tv:focus: div claims the focus lift on the television', (
      tester,
    ) async {
      await pumpBeforeControl(tester, television: true, focusScale: 1.05);

      expect(find.byType(AnimatedScale), findsOneWidget);
    });

    testWidgets('a custom tv breakpoint keeps the div a Tab stop', (
      tester,
    ) async {
      // The parser reads `tv:` as the breakpoint when the flag is off.
      final FocusNode next = await pumpBeforeControl(
        tester,
        television: false,
        screens: {'tv': 700},
      );

      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pump();

      expect(next.hasFocus, isFalse);
    });

    testWidgets(
      'a tv state on an enclosing anchor lets the div claim the lift',
      (tester) async {
        await tester.pumpWidget(
          MaterialApp(
            home: WindTheme(
              data: WindThemeData(focusScale: 1.05),
              child: WAnchor(
                states: const {'tv'},
                onTap: () {},
                child: const WDiv(
                  className: 'ring-0 tv:focus:ring-4',
                  child: SizedBox(width: 40, height: 40),
                ),
              ),
            ),
          ),
        );

        expect(find.byType(AnimatedScale), findsOneWidget);
      },
    );

    testWidgets(
      'a div reading an enclosing anchor ignores focus that is only within it',
      (tester) async {
        final FocusNode anchorNode = FocusNode();
        final FocusNode inputNode = FocusNode();
        addTearDown(anchorNode.dispose);
        addTearDown(inputNode.dispose);

        await tester.pumpWidget(
          MaterialApp(
            home: WindTheme(
              data: WindThemeData(focusScale: 1.05),
              child: WAnchor(
                focusNode: anchorNode,
                states: const {'tv'},
                onTap: () {},
                child: Column(
                  children: [
                    WInput(focusNode: inputNode),
                    const WDiv(
                      className: 'ring-0 tv:focus:ring-4',
                      child: SizedBox(width: 40, height: 40),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );

        final Finder ring = find.descendant(
          of: find.byType(WDiv),
          matching: find.byWidgetPredicate(
            (Widget widget) =>
                widget is DecoratedBox &&
                widget.position == DecorationPosition.foreground &&
                // The ring box is held empty while unfocused (#389).
                (widget.decoration as BoxDecoration).border != null,
          ),
        );

        inputNode.requestFocus();
        await tester.pumpAndSettle();

        expect(anchorNode.hasFocus, isTrue);
        expect(anchorNode.hasPrimaryFocus, isFalse);
        expect(ring, findsNothing);
        expect(
          tester.widget<AnimatedScale>(find.byType(AnimatedScale)).scale,
          1.0,
        );

        anchorNode.requestFocus();
        await tester.pumpAndSettle();

        expect(anchorNode.hasPrimaryFocus, isTrue);
        expect(ring, findsOneWidget);
        expect(
          tester.widget<AnimatedScale>(find.byType(AnimatedScale)).scale,
          closeTo(1.05, 1e-9),
        );
      },
    );

    testWidgets(
      'a div following an enclosing anchor lights for an input inside it',
      (tester) async {
        final FocusNode inputNode = FocusNode();
        addTearDown(inputNode.dispose);

        await tester.pumpWidget(
          MaterialApp(
            home: WindTheme(
              data: WindThemeData(focusScale: 1.05),
              child: WAnchor(
                states: const {'tv'},
                onTap: () {},
                child: WDiv(
                  className: 'ring-0 tv:focus:ring-4',
                  child: WInput(focusNode: inputNode),
                ),
              ),
            ),
          ),
        );

        // The input keeps an unpainted foreground wrapper at all times; only a
        // decoration with a border is a ring.
        final Finder ring = find.descendant(
          of: find.byType(WDiv),
          matching: find.byWidgetPredicate(
            (Widget widget) =>
                widget is DecoratedBox &&
                widget.position == DecorationPosition.foreground &&
                (widget.decoration as BoxDecoration).border != null,
          ),
        );

        expect(ring, findsNothing);
        final EditableTextState editable = tester.state<EditableTextState>(
          find.byType(EditableText),
        );

        inputNode.requestFocus();
        await tester.pumpAndSettle();

        expect(ring, findsOneWidget);
        // The ring lighting does not remount the input it surrounds (#389).
        expect(
          tester.state<EditableTextState>(find.byType(EditableText)),
          same(editable),
        );
        expect(inputNode.hasPrimaryFocus, isTrue);
        expect(
          tester.widget<AnimatedScale>(find.byType(AnimatedScale)).scale,
          closeTo(1.05, 1e-9),
        );
      },
    );

    testWidgets(
      'a div following an enclosing anchor adds no Tab stop of its own',
      (tester) async {
        final FocusNode anchorNode = FocusNode();
        final FocusNode inputNode = FocusNode();
        final FocusNode next = FocusNode();
        addTearDown(anchorNode.dispose);
        addTearDown(inputNode.dispose);
        addTearDown(next.dispose);

        await tester.pumpWidget(
          MaterialApp(
            home: WindTheme(
              data: WindThemeData(),
              child: Column(
                children: [
                  WAnchor(
                    focusNode: anchorNode,
                    states: const {'tv'},
                    onTap: () {},
                    child: WDiv(
                      className: 'ring-0 tv:focus:ring-4',
                      child: WInput(focusNode: inputNode),
                    ),
                  ),
                  Focus(
                    focusNode: next,
                    child: const SizedBox(width: 40, height: 40),
                  ),
                ],
              ),
            ),
          ),
        );

        anchorNode.requestFocus();
        await tester.pump();
        await tester.sendKeyEvent(LogicalKeyboardKey.tab);
        await tester.pump();

        expect(inputNode.hasPrimaryFocus, isTrue);

        await tester.sendKeyEvent(LogicalKeyboardKey.tab);
        await tester.pump();

        expect(next.hasPrimaryFocus, isTrue);
      },
    );

    testWidgets(
      'an enclosing anchor gaining and losing the tv state keeps the subtree',
      (tester) async {
        Set<String> anchorStates = const {};
        late StateSetter setOuter;

        await tester.pumpWidget(
          MaterialApp(
            home: WindTheme(
              data: WindThemeData(),
              child: StatefulBuilder(
                builder: (BuildContext context, StateSetter setState) {
                  setOuter = setState;

                  return WAnchor(
                    states: anchorStates,
                    onTap: () {},
                    child: const WDiv(
                      className: 'ring-0 tv:focus:ring-4',
                      child: _StateProbe(),
                    ),
                  );
                },
              ),
            ),
          ),
        );

        final State<_StateProbe> first = tester.state(find.byType(_StateProbe));

        setOuter(() => anchorStates = const {'tv'});
        await tester.pump();

        expect(tester.state(find.byType(_StateProbe)), same(first));

        setOuter(() => anchorStates = const {});
        await tester.pump();

        expect(tester.state(find.byType(_StateProbe)), same(first));
      },
    );
  });
}

/// A stateful leaf whose [State] identity shows whether its subtree survived.
class _StateProbe extends StatefulWidget {
  const _StateProbe();

  @override
  State<_StateProbe> createState() => _StateProbeState();
}

class _StateProbeState extends State<_StateProbe> {
  @override
  Widget build(BuildContext context) => const SizedBox(width: 40, height: 40);
}
