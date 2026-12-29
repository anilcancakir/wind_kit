import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:wind_kit/src/widgets/wind_equal_height_row.dart';
import 'package:wind_kit/wind_kit.dart';

/// Tests for the column-only smart cross-axis stretch.
///
/// In a `flex flex-col` with NO explicit `items-*` token, each Wind child that
/// lacks an explicit cross-axis width is stretched to the column width (CSS
/// `align-items: stretch` default). Children with explicit widths, non-Wind
/// children, gaps, and `Expanded`/`Flexible` are left untouched. Rows are
/// never affected.
Widget wrapWithTheme(Widget child) {
  return MaterialApp(
    home: WindTheme(
      data: WindThemeData(),
      child: Scaffold(body: child),
    ),
  );
}

void main() {
  setUp(WindParser.clearCache);

  group('smart column stretch', () {
    testWidgets('flex-col child with no width stretches to parent width', (
      tester,
    ) async {
      await tester.pumpWidget(
        wrapWithTheme(
          const SizedBox(
            width: 300,
            child: WDiv(
              className: 'flex flex-col',
              children: [
                WDiv(className: 'bg-red-500', child: SizedBox(height: 10)),
              ],
            ),
          ),
        ),
      );

      expect(tester.takeException(), isNull);
      expect(tester.getSize(find.byType(WDiv).at(1)).width, 300);
    });

    testWidgets('w-32 child keeps its explicit width (no stretch)', (
      tester,
    ) async {
      await tester.pumpWidget(
        wrapWithTheme(
          const SizedBox(
            width: 300,
            child: WDiv(
              className: 'flex flex-col',
              children: [
                WDiv(className: 'w-32 bg-red-500', child: SizedBox(height: 10)),
              ],
            ),
          ),
        ),
      );

      expect(tester.takeException(), isNull);
      // w-32 = 32 * 4px = 128px.
      expect(tester.getSize(find.byType(WDiv).at(1)).width, 128);
    });

    testWidgets('w-1/2 child keeps half width (no stretch)', (tester) async {
      await tester.pumpWidget(
        wrapWithTheme(
          const SizedBox(
            width: 300,
            child: WDiv(
              className: 'flex flex-col',
              children: [
                WDiv(
                  className: 'w-1/2 bg-red-500',
                  child: SizedBox(height: 10),
                ),
              ],
            ),
          ),
        ),
      );

      expect(tester.takeException(), isNull);
      expect(tester.getSize(find.byType(WDiv).at(1)).width, 150);
    });

    testWidgets('w-full child stays full and is NOT double-wrapped', (
      tester,
    ) async {
      await tester.pumpWidget(
        wrapWithTheme(
          const SizedBox(
            width: 300,
            child: WDiv(
              className: 'flex flex-col',
              children: [
                WDiv(
                  className: 'w-full bg-red-500',
                  child: SizedBox(height: 10),
                ),
              ],
            ),
          ),
        ),
      );

      expect(tester.takeException(), isNull);
      expect(tester.getSize(find.byType(WDiv).at(1)).width, 300);

      // w-full already produces one SizedBox(width: infinity) in the child's
      // own pipeline. The stretch wrap must NOT add a second one.
      final column = tester.widget<Column>(find.byType(Column));
      final infinityBoxes = column.children
          .whereType<SizedBox>()
          .where((box) => box.width == double.infinity)
          .length;
      expect(
        infinityBoxes,
        0,
        reason: 'w-full child is treated as explicit cross-width',
      );
    });

    testWidgets('items-start disables stretch (child sizes to content)', (
      tester,
    ) async {
      await tester.pumpWidget(
        wrapWithTheme(
          const SizedBox(
            width: 300,
            child: WDiv(
              className: 'flex flex-col items-start',
              children: [
                WDiv(
                  className: 'bg-red-500',
                  child: SizedBox(width: 40, height: 10),
                ),
              ],
            ),
          ),
        ),
      );

      expect(tester.takeException(), isNull);
      expect(tester.getSize(find.byType(WDiv).at(1)).width, 40);
    });

    testWidgets('items-center disables stretch (child sizes to content)', (
      tester,
    ) async {
      await tester.pumpWidget(
        wrapWithTheme(
          const SizedBox(
            width: 300,
            child: WDiv(
              className: 'flex flex-col items-center',
              children: [
                WDiv(
                  className: 'bg-red-500',
                  child: SizedBox(width: 40, height: 10),
                ),
              ],
            ),
          ),
        ),
      );

      expect(tester.takeException(), isNull);
      expect(tester.getSize(find.byType(WDiv).at(1)).width, 40);
    });

    testWidgets('raw Flutter Container child is left untouched (no stretch)', (
      tester,
    ) async {
      await tester.pumpWidget(
        wrapWithTheme(
          const SizedBox(
            width: 300,
            child: WDiv(
              className: 'flex flex-col',
              children: [
                SizedBox(
                  width: 40,
                  height: 10,
                  child: ColoredBox(color: Color(0xFFFF0000)),
                ),
              ],
            ),
          ),
        ),
      );

      expect(tester.takeException(), isNull);
      // The raw SizedBox keeps its 40px width — not stretched.
      final column = tester.widget<Column>(find.byType(Column));
      final stretched = column.children
          .whereType<SizedBox>()
          .where((box) => box.width == double.infinity)
          .length;
      expect(stretched, 0, reason: 'non-Wind children must not be stretched');
    });

    testWidgets('flex-row child with no height is NOT stretched', (
      tester,
    ) async {
      await tester.pumpWidget(
        wrapWithTheme(
          const SizedBox(
            height: 300,
            child: WDiv(
              className: 'flex flex-row',
              children: [
                WDiv(className: 'bg-red-500', child: SizedBox(width: 10)),
              ],
            ),
          ),
        ),
      );

      expect(tester.takeException(), isNull);
      // Row must not gain any height-stretch SizedBox.
      final row = tester.widget<Row>(find.byType(Row));
      final stretched = row.children
          .whereType<SizedBox>()
          .where((box) => box.height == double.infinity)
          .length;
      expect(stretched, 0, reason: 'Row cross-axis must stay unchanged');
    });

    testWidgets('Expanded/Flexible candidate (flex-1) is not stretch-wrapped', (
      tester,
    ) async {
      await tester.pumpWidget(
        wrapWithTheme(
          const SizedBox(
            width: 300,
            height: 200,
            child: WDiv(
              className: 'flex flex-col',
              children: [
                WDiv(className: 'flex-1 bg-red-500', child: SizedBox()),
              ],
            ),
          ),
        ),
      );

      expect(tester.takeException(), isNull);
      // The flex-1 WDiv (which self-wraps in Expanded during its own build)
      // must be a DIRECT child of the Column, not buried under a stretch
      // SizedBox(width: infinity). A stretch wrap would break the Expanded.
      final column = tester.widget<Column>(find.byType(Column));
      expect(
        column.children.whereType<KeyedSubtree>().length,
        1,
        reason: 'flex-1 child stays a direct Column child (no stretch wrap)',
      );
      final stretched = column.children
          .whereType<SizedBox>()
          .where((box) => box.width == double.infinity)
          .length;
      expect(stretched, 0, reason: 'flex-1 child must not be stretch-wrapped');
      // It self-wraps in Expanded and fills the bounded 200px column height.
      expect(find.byType(Expanded), findsOneWidget);
    });
  });

  group('smart column stretch (interaction wrappers)', () {
    testWidgets('WAnchor wrapping a no-width WDiv stretches to parent width', (
      tester,
    ) async {
      await tester.pumpWidget(
        wrapWithTheme(
          SizedBox(
            width: 300,
            child: WDiv(
              className: 'flex flex-col',
              children: [
                WAnchor(
                  onTap: () {},
                  child: const WDiv(
                    className: 'bg-red-500',
                    child: SizedBox(height: 10),
                  ),
                ),
              ],
            ),
          ),
        ),
      );

      expect(tester.takeException(), isNull);
      expect(tester.getSize(find.byType(WDiv).at(1)).width, 300);
    });

    testWidgets('WAnchor wrapping a WText stretches to parent width', (
      tester,
    ) async {
      await tester.pumpWidget(
        wrapWithTheme(
          SizedBox(
            width: 300,
            child: WDiv(
              className: 'flex flex-col',
              children: [WAnchor(onTap: () {}, child: const WText('x'))],
            ),
          ),
        ),
      );

      expect(tester.takeException(), isNull);
      expect(tester.getSize(find.byType(WAnchor)).width, 300);
    });

    testWidgets('WButton stretches to parent width', (tester) async {
      await tester.pumpWidget(
        wrapWithTheme(
          SizedBox(
            width: 300,
            child: WDiv(
              className: 'flex flex-col',
              children: [WButton(onTap: () {}, child: const WText('x'))],
            ),
          ),
        ),
      );

      expect(tester.takeException(), isNull);
      expect(tester.getSize(find.byType(WButton)).width, 300);
    });

    testWidgets('WAnchor wrapping a w-32 WDiv keeps its width (no stretch)', (
      tester,
    ) async {
      await tester.pumpWidget(
        wrapWithTheme(
          SizedBox(
            width: 300,
            child: WDiv(
              className: 'flex flex-col',
              children: [
                WAnchor(
                  onTap: () {},
                  child: const WDiv(
                    className: 'w-32 bg-red-500',
                    child: SizedBox(height: 10),
                  ),
                ),
              ],
            ),
          ),
        ),
      );

      expect(tester.takeException(), isNull);
      // w-32 = 32 * 4px = 128px; the inner explicit width disables stretch.
      expect(tester.getSize(find.byType(WDiv).at(1)).width, 128);
    });

    testWidgets('stretch-eligible WAnchor in an unbounded-width column does not crash '
        '(degrades to content size)', (tester) async {
      // A flex-col in a bare Row main-axis slot has unbounded width. A
      // stretch-eligible WAnchor would otherwise be wrapped in
      // SizedBox(width: infinity), which throws under an unbounded constraint.
      // The bounded-width LayoutBuilder guard must skip the wrap and let the
      // WAnchor degrade to its content size instead of crashing.
      await tester.pumpWidget(
        wrapWithTheme(
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              WDiv(
                className: 'flex flex-col',
                children: [
                  WAnchor(onTap: () {}, child: const WText('content')),
                ],
              ),
            ],
          ),
        ),
      );

      expect(
        tester.takeException(),
        isNull,
        reason: 'WAnchor smart stretch must not throw on unbounded width',
      );
    });

    testWidgets('WButton with explicit width keeps its width (no stretch)', (
      tester,
    ) async {
      await tester.pumpWidget(
        wrapWithTheme(
          SizedBox(
            width: 300,
            child: WDiv(
              className: 'flex flex-col',
              children: [
                WButton(
                  onTap: () {},
                  className: 'w-32',
                  child: const WText('x'),
                ),
              ],
            ),
          ),
        ),
      );

      expect(tester.takeException(), isNull);
      // w-32 = 128px; the button's own explicit width disables stretch.
      expect(tester.getSize(find.byType(WButton)).width, 128);
    });

    testWidgets('self-flexing WButton (grow) is not stretch-wrapped', (
      tester,
    ) async {
      // A WButton whose className carries a self-flex token (grow) is excluded
      // from the stretch pass by _selfWrapsInFlex, mirroring the direct-WDiv
      // rule. WButton itself does not wrap in Expanded; the exclusion keeps the
      // eligibility rule consistent.
      await tester.pumpWidget(
        wrapWithTheme(
          SizedBox(
            width: 300,
            height: 200,
            child: WDiv(
              className: 'flex flex-col',
              children: [
                WButton(
                  onTap: () {},
                  className: 'grow',
                  child: const WText('x'),
                ),
              ],
            ),
          ),
        ),
      );

      expect(
        tester.takeException(),
        isNull,
        reason: 'self-flexing WButton must not be stretch-wrapped',
      );
    });

    /// Where the only line of [text] is painted, against a 300 wide column.
    Future<Rect> lineIn(
      WidgetTester tester,
      WText text, {
      String column = 'flex flex-col',
      Map<String, String> aliases = const {},
      TextDirection direction = TextDirection.ltr,
    }) async {
      await tester.pumpWidget(
        MaterialApp(
          home: WindTheme(
            data: WindThemeData(aliases: aliases),
            child: Scaffold(
              body: SizedBox(
                width: 300,
                child: Directionality(
                  textDirection: direction,
                  child: WDiv(className: column, children: [text]),
                ),
              ),
            ),
          ),
        ),
      );
      expect(tester.takeException(), isNull);

      final RenderParagraph paragraph = tester.renderObject<RenderParagraph>(
        find.byType(RichText),
      );
      final Rect line = paragraph
          .getBoxesForSelection(
            const TextSelection(baseOffset: 0, extentOffset: 2),
          )
          .first
          .toRect();

      return line.shift(paragraph.localToGlobal(Offset.zero));
    }

    for (final (String name, String column, String text)
        in <(String, String, String)>[
          ('by default', 'flex flex-col', 'text-center'),
          ('under items-stretch', 'flex flex-col items-stretch', 'text-center'),
          ('behind a breakpoint', 'flex flex-col', 'md:text-center'),
          ('from an alias', 'flex flex-col', 'middle'),
          ('from the column', 'flex flex-col text-center', 'font-bold'),
        ]) {
      testWidgets('a centred one-line WText centres in the column $name', (
        tester,
      ) async {
        final Rect line = await lineIn(
          tester,
          WText('ab', className: text),
          column: column,
          aliases: const {'middle': 'text-center'},
        );

        expect(line.center.dx, 150);
      });
    }

    testWidgets('a text-right or text-end one-line WText ends the column', (
      tester,
    ) async {
      for (final String align in ['text-right', 'text-end']) {
        final Rect line = await lineIn(tester, WText('ab', className: align));

        expect(line.right, 300, reason: align);
      }
    });

    testWidgets('an aligned WText keeps its own width and the items-* of the '
        'column', (tester) async {
      // w-32 = 128px, the text centred inside it.
      final Rect fixed = await lineIn(
        tester,
        const WText('ab', className: 'w-32 text-center'),
      );
      expect(fixed.center.dx, 64);

      final Rect ended = await lineIn(
        tester,
        const WText('ab', className: 'text-center'),
        column: 'flex flex-col items-end',
      );
      expect(ended.right, 300);
    });

    testWidgets('a start alignment on the WText beats the column and keeps '
        'the bare tree', (tester) async {
      final Rect line = await lineIn(
        tester,
        const WText('ab', className: 'text-left'),
        column: 'flex flex-col text-center',
      );

      // Material's letter spacing sets the glyph box a fraction in.
      expect(line.left, closeTo(0, 1));
      expect(find.byType(WindCrossStretch), findsNothing);
    });

    testWidgets('the last alignment on the WText decides', (tester) async {
      await lineIn(
        tester,
        const WText('ab', className: 'middle text-left'),
        aliases: const {'middle': 'text-center'},
      );
      expect(find.byType(WindCrossStretch), findsNothing);

      final Rect line = await lineIn(
        tester,
        const WText('ab', className: 'text-left text-center'),
      );
      expect(line.center.dx, 150);
    });

    testWidgets('the style of a WText aligns it, under its className', (
      tester,
    ) async {
      const WindStyle centred = WindStyle(textAlign: TextAlign.center);

      final Rect line = await lineIn(tester, const WText('ab', style: centred));
      expect(line.center.dx, 150);

      await lineIn(
        tester,
        const WText('ab', style: centred, className: 'text-left'),
      );
      expect(find.byType(WindCrossStretch), findsNothing);
    });

    testWidgets('text-justify stretches', (tester) async {
      await lineIn(tester, const WText('ab', className: 'text-justify'));

      expect(tester.getSize(find.byType(WText)).width, 300);
    });

    testWidgets('an alignment in an inactive variant already holds the '
        'stretch', (tester) async {
      for (final String align in ['2xl:text-center', 'selected:text-center']) {
        final Rect line = await lineIn(tester, WText('ab', className: align));

        expect(line.left, closeTo(0, 1), reason: align);
        expect(find.byType(WindCrossStretch), findsOneWidget, reason: align);
      }
    });

    testWidgets('an absolute or self-flexing WText is not stretched', (
      tester,
    ) async {
      for (final String own in ['absolute', 'shrink']) {
        await lineIn(tester, WText('ab', className: '$own text-center'));

        expect(find.byType(WindCrossStretch), findsNothing, reason: own);
      }
    });

    testWidgets('a WText keeps the width its style or size-* sets', (
      tester,
    ) async {
      const TextAlign center = TextAlign.center;

      for (final WText text in const [
        WText('ab', style: WindStyle(width: 128, textAlign: center)),
        WText(
          'ab',
          style: WindStyle(
            constraints: BoxConstraints.tightFor(width: 128),
            textAlign: center,
          ),
        ),
        WText('ab', className: 'size-[128px] text-center'),
      ]) {
        await lineIn(tester, text);

        expect(tester.getSize(find.byType(WText)).width, 128);
      }
    });

    testWidgets('a WText whose style flexes is not stretch-wrapped', (
      tester,
    ) async {
      await lineIn(
        tester,
        const WText(
          'ab',
          style: WindStyle(
            flex: 1,
            flexFit: FlexFit.loose,
            textAlign: TextAlign.center,
          ),
        ),
      );

      expect(find.byType(WindCrossStretch), findsNothing);
    });

    testWidgets('a WDiv keeps the width size-* sets', (tester) async {
      await tester.pumpWidget(
        wrapWithTheme(
          const SizedBox(
            width: 300,
            child: WDiv(
              className: 'flex flex-col',
              children: [WDiv(key: ValueKey('box'), className: 'size-10')],
            ),
          ),
        ),
      );

      expect(
        tester.getSize(find.byKey(const ValueKey('box'))),
        const Size(40, 40),
      );
    });

    testWidgets('an alignment inherited from above the column centres a bare '
        'WText', (tester) async {
      await tester.pumpWidget(
        wrapWithTheme(
          const SizedBox(
            width: 300,
            child: WDiv(
              className: 'text-center',
              child: WDiv(className: 'flex flex-col', children: [WText('ab')]),
            ),
          ),
        ),
      );

      expect(tester.getSize(find.byType(WText)).width, 300);
    });

    testWidgets('a state that aligns the column never remounts its WText', (
      tester,
    ) async {
      for (final String column in [
        'flex flex-col selected:text-center',
        'flex flex-col text-center selected:text-left',
        'flex flex-col selected:text-left',
      ]) {
        // The outer alignment is inherited by the last column alone.
        Widget build(Set<String> states) => wrapWithTheme(
          SizedBox(
            width: 300,
            child: WDiv(
              className: 'text-center',
              child: WDiv(
                key: ValueKey(column),
                className: column,
                states: states,
                children: const [WText('ab')],
              ),
            ),
          ),
        );

        await tester.pumpWidget(build(const {}));
        final Element before = tester.element(find.byType(WText));
        await tester.pumpWidget(build(const {'selected'}));

        expect(tester.element(find.byType(WText)), same(before));
      }
    });

    testWidgets('left and right follow the reading direction', (tester) async {
      const TextDirection rtl = TextDirection.rtl;

      final Rect left = await lineIn(
        tester,
        const WText('ab', className: 'text-left'),
        direction: rtl,
      );
      expect(left.left, closeTo(0, 1));

      final Rect fromColumn = await lineIn(
        tester,
        const WText('ab'),
        column: 'flex flex-col text-left',
        direction: rtl,
      );
      expect(fromColumn.left, closeTo(0, 1));

      final Rect right = await lineIn(
        tester,
        const WText('ab', className: 'text-right'),
        direction: rtl,
      );
      expect(right.right, closeTo(300, 1));
      expect(find.byType(WindCrossStretch), findsNothing);
    });

    testWidgets('bare WText direct column child is still NOT stretched', (
      tester,
    ) async {
      await tester.pumpWidget(
        wrapWithTheme(
          const SizedBox(
            width: 300,
            child: WDiv(className: 'flex flex-col', children: [WText('x')]),
          ),
        ),
      );

      expect(tester.takeException(), isNull);
      // The bare WText leaf must not be wrapped in a stretch SizedBox.
      final column = tester.widget<Column>(find.byType(Column));
      final stretched = column.children
          .whereType<SizedBox>()
          .where((box) => box.width == double.infinity)
          .length;
      expect(
        stretched,
        0,
        reason: 'bare WText leaf stays unstretched (existing exclusion)',
      );
    });
  });

  group('smart column stretch — edge cases', () {
    testWidgets('bounded-width column in a vertical scroll still stretches', (
      tester,
    ) async {
      // Height is unbounded (scroll), width is bounded → child fills width.
      await tester.pumpWidget(
        wrapWithTheme(
          SizedBox(
            width: 280,
            child: SingleChildScrollView(
              child: WDiv(
                className: 'flex flex-col',
                children: const [
                  WDiv(className: 'bg-red-500', child: SizedBox(height: 10)),
                ],
              ),
            ),
          ),
        ),
      );

      expect(tester.takeException(), isNull);
      expect(tester.getSize(find.byType(WDiv).at(1)).width, 280);
    });

    testWidgets('unbounded-width column does not crash (degrades gracefully)', (
      tester,
    ) async {
      // A flex-col placed where width is unbounded (a bare Row main-axis slot).
      // The stretch wrap must not force an infinite-width render error.
      await tester.pumpWidget(
        wrapWithTheme(
          Row(
            mainAxisSize: MainAxisSize.min,
            children: const [
              WDiv(
                className: 'flex flex-col',
                children: [
                  WDiv(className: 'bg-red-500', child: Text('content')),
                ],
              ),
            ],
          ),
        ),
      );

      expect(
        tester.takeException(),
        isNull,
        reason: 'smart stretch must not throw on an unbounded-width column',
      );
    });

    testWidgets('basis-* column child is not additionally width-stretched', (
      tester,
    ) async {
      // A basis-* child resolves to a sized SizedBox; the stretch pass skips
      // SizedBox children, so it is not double-wrapped to full width.
      await tester.pumpWidget(
        wrapWithTheme(
          const SizedBox(
            width: 300,
            height: 400,
            child: WDiv(
              className: 'flex flex-col',
              children: [
                WDiv(className: 'basis-1/2 bg-red-500', child: Text('half')),
              ],
            ),
          ),
        ),
      );

      expect(tester.takeException(), isNull);
    });
  });
}
