import 'package:flutter/gestures.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:wind_kit/wind_kit.dart';

/// The no-break space and the word joiner a `whitespace-nowrap` span draws.
const String nbsp = '\u00A0';
const String joiner = '\u2060';

Widget wrapWithTheme(
  Widget child, {
  Brightness brightness = Brightness.light,
  Map<String, String> aliases = const {},
}) {
  return MaterialApp(
    home: WindTheme(
      data: WindThemeData(
        brightness: brightness,
        syncWithSystem: false,
        aliases: aliases,
      ),
      child: Scaffold(
        body: Align(alignment: Alignment.topLeft, child: child),
      ),
    ),
  );
}

RenderParagraph paragraphOf(WidgetTester tester) =>
    tester.renderObject<RenderParagraph>(find.byType(RichText));

String plainTextOf(WidgetTester tester) =>
    paragraphOf(tester).text.toPlainText(includeSemanticsLabels: false);

/// The style the run drawing exactly [text] is painted with, every enclosing
/// span merged in.
TextStyle styleOf(WidgetTester tester, String text) {
  TextStyle? visit(InlineSpan span, TextStyle inherited) {
    final TextStyle style = inherited.merge(span.style);
    if (span is! TextSpan) return null;
    if (span.text == text) return style;
    for (final InlineSpan child in span.children ?? const <InlineSpan>[]) {
      final TextStyle? found = visit(child, style);
      if (found != null) return found;
    }
    return null;
  }

  return visit(paragraphOf(tester).text, const TextStyle())!;
}

/// How many lines the run [text] is laid out on.
int linesOf(WidgetTester tester, String text) {
  final int start = plainTextOf(tester).indexOf(text);
  expect(start, isNonNegative, reason: '"$text" is not drawn');

  return paragraphOf(tester)
      .getBoxesForSelection(
        TextSelection(baseOffset: start, extentOffset: start + text.length),
      )
      .map((TextBox box) => box.top)
      .toSet()
      .length;
}

void main() {
  setUp(WindParser.clearCache);

  group('WSpan', () {
    test('compares by value', () {
      final span = WSpan(['a', 'b'].join(), className: 'font-bold');

      expect(span, const WSpan('ab', className: 'font-bold'));
      expect(span.hashCode, const WSpan('ab', className: 'font-bold').hashCode);
      expect(span, isNot(const WSpan('ab')));
      expect(span, isNot(const WSpan('a', className: 'font-bold')));
    });
  });

  group('WText.rich paragraph (#410)', () {
    testWidgets('draws its spans as one paragraph', (tester) async {
      const text = WText.rich([
        WSpan('Stir '),
        WSpan('6 minutes', className: 'font-bold'),
        WSpan(' over low heat.'),
      ]);
      await tester.pumpWidget(wrapWithTheme(text));

      expect(find.byType(RichText), findsOneWidget);
      expect(plainTextOf(tester), 'Stir 6 minutes over low heat.');
      expect(text.data, 'Stir 6 minutes over low heat.');
    });

    testWidgets('a span without a className takes the parent style', (
      tester,
    ) async {
      await tester.pumpWidget(
        wrapWithTheme(
          const WText.rich([
            WSpan('plain'),
            WSpan('bold', className: 'font-bold'),
          ], className: 'text-[20px] text-red-500 italic font-light'),
        ),
      );

      final TextStyle plain = styleOf(tester, 'plain');
      expect(plain.fontSize, 20);
      expect(plain.color, WindThemeData().getColor('red', 500));
      expect(plain.fontStyle, FontStyle.italic);
      expect(plain.fontWeight, FontWeight.w300);

      final TextStyle bold = styleOf(tester, 'bold');
      expect(bold.fontWeight, FontWeight.w700);
      expect(bold, plain.copyWith(fontWeight: FontWeight.w700));
    });

    testWidgets('a span sets size, style, decoration and background', (
      tester,
    ) async {
      await tester.pumpWidget(
        wrapWithTheme(
          const WText.rich([
            WSpan('a'),
            WSpan(
              'b',
              className:
                  'text-[30px] not-italic line-through decoration-red-500 '
                  'font-mono bg-yellow-200',
            ),
          ], className: 'text-[20px] italic underline'),
        ),
      );

      final TextStyle style = styleOf(tester, 'b');
      expect(style.fontSize, 30);
      expect(style.fontStyle, FontStyle.normal);
      expect(style.decoration, TextDecoration.lineThrough);
      expect(style.decorationColor, WindThemeData().getColor('red', 500));
      expect(style.fontFamily, WindThemeData().fontFamilies['mono']);
      expect(style.backgroundColor, WindThemeData().getColor('yellow', 200));
      expect(styleOf(tester, 'a').backgroundColor, isNull);
    });

    for (final (brightness, shade) in [
      (Brightness.light, 600),
      (Brightness.dark, 300),
    ]) {
      testWidgets('a span colour follows ${brightness.name} mode', (
        tester,
      ) async {
        await tester.pumpWidget(
          wrapWithTheme(
            const WText.rich([
              WSpan('a'),
              WSpan('b', className: 'text-blue-600 dark:text-blue-300'),
            ], className: 'text-red-500 dark:text-red-200'),
            brightness: brightness,
          ),
        );

        expect(
          styleOf(tester, 'b').color,
          WindThemeData().getColor('blue', shade),
        );
      });
    }

    testWidgets('an alias works on a span', (tester) async {
      await tester.pumpWidget(
        wrapWithTheme(
          const WText.rich([WSpan('6 min', className: 'accent')]),
          aliases: const {'accent': 'text-green-500 whitespace-nowrap'},
        ),
      );

      expect(
        styleOf(tester, '6${nbsp}min').color,
        WindThemeData().getColor('green', 500),
      );
    });

    testWidgets('foregroundColor is the base a span colour wins over', (
      tester,
    ) async {
      const brand = Color(0xFF112233);
      await tester.pumpWidget(
        wrapWithTheme(
          const WText.rich(
            [
              WSpan('a'),
              WSpan('b', className: 'font-bold'),
              WSpan('c', className: 'text-red-500'),
            ],
            className: 'text-blue-500',
            foregroundColor: brand,
          ),
        ),
      );

      expect(styleOf(tester, 'a').color, brand);
      expect(styleOf(tester, 'b').color, brand);
      expect(styleOf(tester, 'c').color, WindThemeData().getColor('red', 500));
    });

    testWidgets('bare spans take the neutral colour and a direction', (
      tester,
    ) async {
      await tester.pumpWidget(
        MediaQuery(
          data: const MediaQueryData(),
          child: WindTheme(
            data: WindThemeData(),
            child: const WText.rich([
              WSpan('a'),
              WSpan('b', className: 'font-bold'),
            ]),
          ),
        ),
      );

      expect(tester.takeException(), isNull);
      expect(styleOf(tester, 'a').color, Colors.black);
      expect(styleOf(tester, 'b').color, Colors.black);
      expect(styleOf(tester, 'b').decoration, isNull);
    });

    testWidgets('layout classes on a span are ignored', (tester) async {
      Future<Size> sizeWith(String? className) async {
        await tester.pumpWidget(
          wrapWithTheme(
            WText.rich([
              const WSpan('one two '),
              WSpan('three four', className: className),
            ], className: 'text-[10px]'),
          ),
        );

        return tester.getSize(find.byType(WText));
      }

      final Size bare = await sizeWith(null);
      final Size styled = await sizeWith(
        'p-4 m-4 w-96 h-20 flex-1 truncate line-clamp-1 text-center '
        'self-center border-2',
      );

      expect(styled, bare);
      expect(plainTextOf(tester), 'one two three four');
      expect(find.byType(Expanded), findsNothing);
      expect(paragraphOf(tester).maxLines, isNull);
    });

    testWidgets('truncate and line-clamp cover the whole paragraph', (
      tester,
    ) async {
      for (final (className, lines) in [('truncate', 1), ('line-clamp-2', 2)]) {
        await tester.pumpWidget(
          wrapWithTheme(
            SizedBox(
              width: 60,
              child: WText.rich(const [
                WSpan('one two three '),
                WSpan('four five six seven', className: 'font-bold'),
              ], className: '$className p-1 text-[10px] leading-[10px]'),
            ),
          ),
        );

        final RenderParagraph paragraph = paragraphOf(tester);
        expect(paragraph.maxLines, lines);
        expect(paragraph.overflow, TextOverflow.ellipsis);
        expect(paragraph.didExceedMaxLines, isTrue);
        expect(paragraph.size.height, 10.0 * lines);
      }
    });

    testWidgets('span classNames stay in the parser cache', (tester) async {
      Widget text() => wrapWithTheme(
        // Not const, so the second pump builds again.
        WText.rich([
          for (final String part in ['a', 'b'])
            WSpan(part, className: 'font-bold'),
        ], className: 'text-lg'),
      );
      await tester.pumpWidget(text());
      final int entries = WindParser.cacheSize;

      await tester.pumpWidget(text());

      expect(entries, 2);
      expect(WindParser.cacheSize, entries);
    });
  });

  group('WText.rich inherited metrics (#410)', () {
    testWidgets('em tracking resolves against the span, then the parent', (
      tester,
    ) async {
      await tester.pumpWidget(
        wrapWithTheme(
          const WDiv(
            className: 'text-[50px]',
            child: WText.rich([
              WSpan('a', className: 'tracking-[0.1em]'),
              WSpan('b', className: 'tracking-[0.1em] text-[40px]'),
              WSpan('c', className: 'text-[40px]'),
              WSpan('d', className: 'tracking-[3px]'),
            ], className: 'text-[20px] tracking-[0.2em]'),
          ),
        ),
      );

      expect(styleOf(tester, 'a').letterSpacing, closeTo(2, 1e-9));
      expect(styleOf(tester, 'b').letterSpacing, closeTo(4, 1e-9));
      // As in CSS, the length is inherited and not the em.
      expect(styleOf(tester, 'c').letterSpacing, closeTo(4, 1e-9));
      expect(styleOf(tester, 'd').letterSpacing, 3);
    });

    testWidgets('em tracking falls back to the ambient size', (tester) async {
      await tester.pumpWidget(
        wrapWithTheme(
          const WDiv(
            className: 'text-[50px]',
            child: WText.rich([WSpan('a', className: 'tracking-[0.1em]')]),
          ),
        ),
      );

      expect(styleOf(tester, 'a').letterSpacing, closeTo(5, 1e-9));
    });

    testWidgets('em tracking uses the textStyle size of the parent', (
      tester,
    ) async {
      await tester.pumpWidget(
        wrapWithTheme(
          const WText.rich(
            [WSpan('a', className: 'tracking-[0.1em]')],
            className: 'text-[20px]',
            textStyle: TextStyle(fontSize: 30),
          ),
        ),
      );

      expect(styleOf(tester, 'a').letterSpacing, closeTo(3, 1e-9));
    });

    testWidgets('a pixel leading resolves against the parent size', (
      tester,
    ) async {
      await tester.pumpWidget(
        wrapWithTheme(
          const WText.rich([
            WSpan('a', className: 'leading-[30px]'),
            WSpan('b', className: 'leading-[30px] text-[10px]'),
          ], className: 'text-[20px]'),
        ),
      );

      expect(styleOf(tester, 'a').height, 1.5);
      expect(styleOf(tester, 'b').height, 3);
    });

    testWidgets('numeric features compose over the parent ones', (
      tester,
    ) async {
      await tester.pumpWidget(
        wrapWithTheme(
          const WDiv(
            className: 'slashed-zero',
            child: WText.rich(
              [
                WSpan('a'),
                WSpan('b', className: 'proportional-nums'),
                WSpan('c', className: 'normal-nums'),
              ],
              className: 'tabular-nums',
              textStyle: TextStyle(fontFeatures: [FontFeature('ss01')]),
            ),
          ),
        ),
      );

      expect(
        styleOf(tester, 'a').fontFeatures,
        unorderedEquals(const [
          FontFeature.slashedZero(),
          FontFeature.tabularFigures(),
          FontFeature('ss01'),
        ]),
      );
      expect(
        styleOf(tester, 'b').fontFeatures,
        unorderedEquals(const [
          FontFeature.slashedZero(),
          FontFeature.proportionalFigures(),
          FontFeature('ss01'),
        ]),
      );
      expect(styleOf(tester, 'c').fontFeatures, const [FontFeature('ss01')]);
    });
  });

  group('WText.rich text transform (#410)', () {
    Widget localized(Widget child, String language) => Localizations(
      locale: Locale(language),
      delegates: const [DefaultWidgetsLocalizations.delegate],
      child: Directionality(
        textDirection: TextDirection.ltr,
        child: WindTheme(data: WindThemeData(), child: child),
      ),
    );

    testWidgets('a span inherits, replaces or resets the transform', (
      tester,
    ) async {
      await tester.pumpWidget(
        localized(
          const WText.rich([
            WSpan('one '),
            WSpan('Two ', className: 'normal-case'),
            WSpan('THREE ', className: 'lowercase'),
            WSpan('four', className: 'font-bold'),
          ], className: 'uppercase'),
          'en',
        ),
      );

      expect(plainTextOf(tester), 'ONE Two three FOUR');
    });

    for (final language in ['tr', 'az']) {
      testWidgets('casing follows the $language locale', (tester) async {
        await tester.pumpWidget(
          localized(
            const WText.rich([
              WSpan('izleyici '),
              WSpan('ILIK', className: 'lowercase'),
              WSpan(' ince', className: 'capitalize'),
            ], className: 'uppercase'),
            language,
          ),
        );

        expect(plainTextOf(tester), 'İZLEYİCİ ılık İnce');
      });
    }

    testWidgets('capitalize reads a word across spans', (tester) async {
      await tester.pumpWidget(
        localized(
          const WText.rich([
            WSpan('the 3'),
            WSpan('rd', className: 'text-xs'),
            WSpan(' par'),
            WSpan('gone ', className: 'hidden'),
            WSpan('ty', className: 'font-bold'),
          ], className: 'capitalize'),
          'en',
        ),
      );

      expect(plainTextOf(tester), 'The 3rd Party');
    });
  });

  group('WText.rich whitespace-nowrap (#410)', () {
    Future<void> pumpAt(WidgetTester tester, double width, List<WSpan> spans) =>
        tester.pumpWidget(
          wrapWithTheme(
            SizedBox(
              width: width,
              child: WText.rich(
                spans,
                className: 'text-[10px] leading-[10px] tracking-[0px]',
              ),
            ),
          ),
        );

    testWidgets('keeps the words of a span on one line', (tester) async {
      // The test font draws every glyph 10 wide: 'Stir 6 ' fits in 100 and
      // 'minutes' does not.
      await pumpAt(tester, 100, const [
        WSpan('Stir '),
        WSpan('6 minutes'),
        WSpan(' over'),
      ]);
      expect(linesOf(tester, '6 minutes'), 2);

      await pumpAt(tester, 100, const [
        WSpan('Stir '),
        WSpan('6 minutes', className: 'whitespace-nowrap'),
        WSpan(' over'),
      ]);
      expect(linesOf(tester, '6${nbsp}minutes'), 1);
      expect(plainTextOf(tester), 'Stir 6${nbsp}minutes over');
      expect(paragraphOf(tester).size.height, 30);
    });

    for (final (name, separator) in [
      ('hyphen', '-'),
      ('slash', '/'),
      ('en dash', '\u2013'),
      ('em dash', '\u2014'),
      ('hyphen character', '\u2010'),
      ('pipe', '|'),
      ('question mark', '?'),
      ('exclamation mark', '!'),
      ('closing brace', '}'),
      ('ellipsis', '\u2026'),
      ('soft hyphen', '\u00AD'),
      ('thin space', '\u2009'),
      ('en space', '\u2002'),
      ('ideographic space', '\u3000'),
      ('tab', '\t'),
      ('zero-width space', '\u200B'),
    ]) {
      testWidgets('joins the break a $name gives', (tester) async {
        final String text = 'half${separator}hour';
        await pumpAt(tester, 90, [const WSpan('a '), WSpan(text)]);
        expect(linesOf(tester, text), 2, reason: 'breaks without the class');

        await pumpAt(tester, 90, [
          const WSpan('a '),
          WSpan(text, className: 'text-nowrap'),
        ]);
        final String drawn = plainTextOf(tester).substring(2);
        expect(linesOf(tester, drawn), 1);
        expect(drawn.replaceAll(joiner, ''), text.replaceAll('\u200B', ''));
      });
    }

    testWidgets('a combining mark stays on the hyphen it belongs to', (
      tester,
    ) async {
      await pumpAt(tester, 200, const [
        WSpan('a-\u0301b-c', className: 'whitespace-nowrap'),
      ]);

      expect(plainTextOf(tester), 'a-\u0301b-${joiner}c');
    });

    testWidgets('the joined characters add no width', (tester) async {
      Future<double> widthWith(String? className) async {
        await tester.pumpWidget(
          wrapWithTheme(
            WText.rich([
              WSpan('a b-c/d', className: className),
            ], className: 'text-[10px] tracking-[0px]'),
          ),
        );

        return tester.getSize(find.byType(RichText)).width;
      }

      expect(await widthWith('whitespace-nowrap'), await widthWith(null));
    });

    testWidgets('a line may still break before and after the span', (
      tester,
    ) async {
      await pumpAt(tester, 50, const [
        WSpan('one '),
        WSpan('two-', className: 'whitespace-nowrap'),
        WSpan('three'),
      ]);

      expect(linesOf(tester, 'two-'), 1);
      expect(plainTextOf(tester), 'one two-three');
      expect(paragraphOf(tester).size.height, 30);
    });

    testWidgets('a space at the edge of the span holds its neighbour', (
      tester,
    ) async {
      await pumpAt(tester, 80, const [
        WSpan('one '),
        WSpan('two ', className: 'whitespace-nowrap'),
        WSpan('six'),
      ]);

      expect(linesOf(tester, 'two${nbsp}six'), 1);
      expect(paragraphOf(tester).size.height, 20);
    });

    testWidgets('a span longer than the line breaks inside a word', (
      tester,
    ) async {
      await pumpAt(tester, 50, const [
        WSpan('one two three', className: 'whitespace-nowrap'),
      ]);

      expect(paragraphOf(tester).size.width, lessThanOrEqualTo(50));
      expect(linesOf(tester, plainTextOf(tester)), 3);
      expect(tester.takeException(), isNull);
    });

    testWidgets('truncate on a span joins nothing, with it nowrap still does', (
      tester,
    ) async {
      await pumpAt(tester, 200, const [
        WSpan('a b', className: 'truncate'),
        WSpan('c d', className: 'truncate whitespace-nowrap'),
        WSpan('e f', className: 'line-clamp-1 whitespace-nowrap'),
      ]);

      expect(plainTextOf(tester), 'a bc${nbsp}de${nbsp}f');
    });
  });

  group('WText.rich hidden spans and states (#410)', () {
    testWidgets('hidden drops a span under its prefix', (tester) async {
      final SemanticsHandle handle = tester.ensureSemantics();
      try {
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.reset);
        const text = WText.rich([
          WSpan('Save'),
          WSpan(' all', className: 'md:hidden'),
        ]);

        tester.view.physicalSize = const Size(600, 800);
        await tester.pumpWidget(wrapWithTheme(text));
        expect(plainTextOf(tester), 'Save all');
        expect(find.bySemanticsLabel('Save all'), findsOneWidget);

        tester.view.physicalSize = const Size(1000, 800);
        await tester.pump();
        expect(plainTextOf(tester), 'Save');
        expect(find.bySemanticsLabel('Save'), findsOneWidget);
        expect(text.data, 'Save all');
      } finally {
        handle.dispose();
      }
    });

    testWidgets('a custom state of the parent reaches the spans', (
      tester,
    ) async {
      await tester.pumpWidget(
        wrapWithTheme(
          const WText.rich(
            [WSpan('a', className: 'selected:font-bold')],
            states: {'selected'},
          ),
        ),
      );

      expect(styleOf(tester, 'a').fontWeight, FontWeight.w700);
    });

    testWidgets('hover: on a span follows the anchor around the text', (
      tester,
    ) async {
      const hovering = 'hover:font-bold';
      await tester.pumpWidget(
        wrapWithTheme(
          Column(
            children: [
              const WText.rich([WSpan('a', className: hovering)]),
              WAnchor(
                onTap: () {},
                child: const WText.rich([WSpan('b', className: hovering)]),
              ),
            ],
          ),
        ),
      );
      final TestGesture gesture = await tester.createGesture(
        kind: PointerDeviceKind.mouse,
      );
      addTearDown(gesture.removePointer);
      await gesture.addPointer(location: const Offset(700, 500));

      FontWeight? weightOf(String text) {
        final Text widget = tester.widget<Text>(find.text(text));
        return (widget.textSpan! as TextSpan)
            .children!
            .single
            .style!
            .fontWeight;
      }

      await gesture.moveTo(tester.getCenter(find.text('b')));
      await tester.pumpAndSettle();
      expect(weightOf('b'), FontWeight.w700);

      await gesture.moveTo(tester.getCenter(find.text('a')));
      await tester.pumpAndSettle();
      expect(weightOf('a'), isNull, reason: 'no anchor publishes the hover');
      expect(weightOf('b'), isNull);
    });
  });

  group('WText.rich semantics and selection (#410)', () {
    const spans = [
      WSpan('Stir '),
      WSpan('6 to-do minutes', className: 'whitespace-nowrap'),
      WSpan(' over', className: 'uppercase'),
    ];

    testWidgets('reads as one string in one node', (tester) async {
      final SemanticsHandle handle = tester.ensureSemantics();
      try {
        await tester.pumpWidget(wrapWithTheme(const WText.rich(spans)));

        final SemanticsNode node = tester.getSemantics(find.byType(RichText));
        expect(node.label, 'Stir 6 to-do minutes OVER');
        expect(node.childrenCount, 0);
      } finally {
        handle.dispose();
      }
    });

    for (final selectable in [false, true]) {
      testWidgets('semanticsLabel replaces the text, selectable: $selectable', (
        tester,
      ) async {
        final SemanticsHandle handle = tester.ensureSemantics();
        try {
          await tester.pumpWidget(
            wrapWithTheme(
              WText.rich(spans, selectable: selectable, semanticsLabel: 'Stir'),
            ),
          );

          expect(find.bySemanticsLabel('Stir'), findsOneWidget);
          expect(find.bySemanticsLabel(RegExp('minutes')), findsNothing);
        } finally {
          handle.dispose();
        }
      });
    }

    testWidgets('selectable renders the styled spans', (tester) async {
      final SemanticsHandle handle = tester.ensureSemantics();
      try {
        for (final text in const [
          WText.rich(spans, selectable: true, className: 'text-center'),
          WText.rich(spans, className: 'selectable text-center'),
        ]) {
          await tester.pumpWidget(wrapWithTheme(text));

          final SelectableText widget = tester.widget(
            find.byType(SelectableText),
          );
          expect(widget.textAlign, TextAlign.center);
          expect(
            widget.textSpan!.toPlainText(includeSemanticsLabels: false),
            'Stir 6${nbsp}to-${joiner}do${nbsp}minutes OVER',
          );
          expect(
            tester.getSemantics(find.byType(EditableText)).value,
            'Stir 6 to-do minutes OVER',
          );
        }
      } finally {
        handle.dispose();
      }
    });

    testWidgets('selectable on a span is ignored', (tester) async {
      await tester.pumpWidget(
        wrapWithTheme(const WText.rich([WSpan('a', className: 'selectable')])),
      );

      expect(find.byType(SelectableText), findsNothing);
    });
  });
}
