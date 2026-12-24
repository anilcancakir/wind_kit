import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:wind_kit/src/widgets/wind_equal_height_row.dart';
import 'package:wind_kit/wind_kit.dart';

Widget wrapWithTheme(Widget child, {Map<String, String> aliases = const {}}) =>
    MaterialApp(
      home: WindTheme(
        data: WindThemeData(aliases: aliases),
        child: Scaffold(body: child),
      ),
    );

void setWidth(WidgetTester tester, double width) {
  tester.view.physicalSize = Size(width, 800);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
}

/// The box of the card that holds [text]: its border.
Rect cardOf(WidgetTester tester, String text) => tester.getRect(
  find.ancestor(of: find.text(text), matching: find.byType(DecoratedBox)).first,
);

const Widget tallCard = WDiv(
  className: 'flex flex-col p-2 border',
  children: [WText('A'), WText('1'), WText('2'), WText('3')],
);

Widget priceCard(
  String name, {
  String className = 'flex flex-col p-2 border',
  String priceClass = 'mt-auto',
}) => WDiv(
  className: className,
  children: [
    WText(name),
    WText('$name price', className: priceClass),
  ],
);

/// A column whose number of lines follows [lines], as a stateful cell would.
Widget growingLines(ValueListenable<int> lines) => ValueListenableBuilder<int>(
  valueListenable: lines,
  builder: (context, count, _) => WDiv(
    className: 'flex flex-col',
    children: [for (var i = 0; i < count; i++) WText('line $i')],
  ),
);

Widget grid(List<Widget> children, {String cols = 'grid-cols-3'}) => WDiv(
  className: 'grid $cols items-stretch gap-2 w-full',
  children: children,
);

/// p-2 plus the 1px border.
const double inset = 9;

void main() {
  setUp(WindParser.clearCache);

  group('grid items-stretch fills the cell content (#463)', () {
    testWidgets('mt-auto puts the price at the bottom of each card', (
      tester,
    ) async {
      setWidth(tester, 390);
      await tester.pumpWidget(
        wrapWithTheme(grid([tallCard, priceCard('B'), priceCard('C')])),
      );

      expect(tester.takeException(), isNull);
      expect(cardOf(tester, 'B').height, cardOf(tester, 'A').height);
      expect(cardOf(tester, 'C').height, cardOf(tester, 'A').height);
      for (final name in ['B', 'C']) {
        expect(
          tester.getRect(find.text('$name price')).bottom,
          cardOf(tester, name).bottom - inset,
        );
      }
    });

    testWidgets('justify-between puts the price at the bottom', (tester) async {
      setWidth(tester, 390);
      await tester.pumpWidget(
        wrapWithTheme(
          grid([
            tallCard,
            priceCard(
              'B',
              className: 'flex flex-col justify-between p-2 border',
              priceClass: '',
            ),
          ]),
        ),
      );

      expect(tester.takeException(), isNull);
      expect(
        tester.getRect(find.text('B price')).bottom,
        cardOf(tester, 'B').bottom - inset,
      );
    });

    testWidgets('theme aliases for flex-1, mt-auto and h-10 do what the '
        'classes do', (tester) async {
      setWidth(tester, 390);
      await tester.pumpWidget(
        wrapWithTheme(
          grid([
            tallCard,
            const WDiv(
              className: 'flex flex-col p-2 border',
              children: [
                WDiv(className: 'fill bg-blue-500', child: WText('middle')),
                WText('B price', className: 'foot'),
              ],
            ),
            const WDiv(className: 'short border', child: WText('C')),
          ]),
          aliases: {'fill': 'flex-1', 'foot': 'mt-auto', 'short': 'h-10'},
        ),
      );

      expect(tester.takeException(), isNull);
      expect(cardOf(tester, 'B price').height, cardOf(tester, 'A').height);
      expect(
        tester.getRect(find.text('B price')).bottom,
        cardOf(tester, 'B price').bottom - inset,
      );
      expect(cardOf(tester, 'middle').height, 60);
      expect(cardOf(tester, 'C').height, 40);
    });

    testWidgets('a flex-1 child takes the free height of the card', (
      tester,
    ) async {
      setWidth(tester, 390);
      await tester.pumpWidget(
        wrapWithTheme(
          grid([
            tallCard,
            const WDiv(
              className: 'flex flex-col p-2 border',
              children: [
                WText('B'),
                WDiv(className: 'flex-1 bg-blue-500', child: WText('middle')),
                WText('B price'),
              ],
            ),
          ]),
        ),
      );

      expect(tester.takeException(), isNull);
      expect(
        tester.getRect(find.text('B price')).bottom,
        cardOf(tester, 'B').bottom - inset,
      );
      // 80px of content less the two 20px lines around it.
      expect(cardOf(tester, 'middle').height, 40);
    });

    // `w-full` makes the share a tight width, the second way to a tight box.
    for (final grows in ['flex-1', 'flex-1 w-full']) {
      testWidgets('the row grows when content inside a $grows child grows', (
        tester,
      ) async {
        setWidth(tester, 390);
        final ValueNotifier<int> lines = ValueNotifier<int>(1);
        addTearDown(lines.dispose);
        await tester.pumpWidget(
          wrapWithTheme(
            grid([
              const WDiv(className: 'border', child: WText('A')),
              WDiv(
                className: 'flex flex-col border',
                children: [
                  WDiv(className: grows, child: growingLines(lines)),
                  const WText('foot'),
                ],
              ),
            ]),
          ),
        );
        expect(cardOf(tester, 'A').height, 42);

        lines.value = 4;
        await tester.pump();

        expect(tester.takeException(), isNull);
        expect(cardOf(tester, 'A').height, 102);
        expect(tester.getRect(find.text('foot')).bottom, 101);
      });
    }

    testWidgets('the row grows with a lone flex-1 child under items-stretch', (
      tester,
    ) async {
      setWidth(tester, 390);
      final ValueNotifier<int> lines = ValueNotifier<int>(1);
      addTearDown(lines.dispose);
      await tester.pumpWidget(
        wrapWithTheme(
          grid([
            const WDiv(className: 'border', child: WText('A')),
            WDiv(
              className: 'flex flex-col items-stretch border',
              child: WDiv(className: 'flex-1', child: growingLines(lines)),
            ),
          ]),
        ),
      );
      expect(cardOf(tester, 'A').height, 22);

      lines.value = 4;
      await tester.pump();

      expect(tester.takeException(), isNull);
      expect(cardOf(tester, 'A').height, 82);
    });

    testWidgets('a single flex-1 child under items-stretch stays as wide', (
      tester,
    ) async {
      setWidth(tester, 390);
      await tester.pumpWidget(
        wrapWithTheme(
          grid([
            tallCard,
            const WDiv(
              className: 'flex flex-col items-stretch p-2 border',
              child: WDiv(className: 'flex-1 bg-blue-500', child: WText('m')),
            ),
          ]),
        ),
      );

      expect(tester.takeException(), isNull);
      final Rect child = cardOf(tester, 'm');
      expect(child.height, 80);
      expect(
        child.left,
        moreOrLessEquals(cardOf(tester, 'A').right + 8 + inset),
      );
      expect(
        child.width,
        moreOrLessEquals(cardOf(tester, 'A').width - 2 * inset),
      );
    });

    testWidgets('a centred flex-1 column keeps its width and centres', (
      tester,
    ) async {
      setWidth(tester, 390);
      await tester.pumpWidget(
        wrapWithTheme(
          grid([
            tallCard,
            const WDiv(
              className: 'flex flex-col items-center p-2 border',
              children: [
                WDiv(className: 'flex-1 w-4 bg-blue-500', child: WText('m')),
                WText('B foot'),
              ],
            ),
          ]),
        ),
      );

      final Rect card = cardOf(tester, 'B foot');
      expect(cardOf(tester, 'm').center.dx, card.center.dx);
      expect(cardOf(tester, 'm').height, 60);
    });

    testWidgets('flex-1 children of unequal content overflow nothing', (
      tester,
    ) async {
      setWidth(tester, 390);
      await tester.pumpWidget(
        wrapWithTheme(
          grid([
            const WDiv(
              className: 'flex flex-col border',
              children: [
                WDiv(className: 'flex-1', child: WText('one')),
                WDiv(
                  className: 'flex-1 flex flex-col',
                  children: [WText('two'), WText('three'), WText('four')],
                ),
              ],
            ),
            const WDiv(className: 'border', child: WText('D')),
          ]),
        ),
      );

      expect(tester.takeException(), isNull);
      // Equal shares of twice the taller child, as CSS sizes the column.
      expect(cardOf(tester, 'D').height, 120 + 2);
    });

    testWidgets('a mt-auto card sits still when the row is its own height', (
      tester,
    ) async {
      setWidth(tester, 390);
      await tester.pumpWidget(
        wrapWithTheme(grid([priceCard('B'), priceCard('C')])),
      );

      expect(cardOf(tester, 'B').height, 40 + 2 * inset);
      expect(tester.getRect(find.text('B price')).top, inset + 20);
    });

    testWidgets('md:mt-auto applies only from its breakpoint', (tester) async {
      for (final (width, bottom) in [(390.0, false), (900.0, true)]) {
        setWidth(tester, width);
        await tester.pumpWidget(
          wrapWithTheme(
            grid([tallCard, priceCard('B', priceClass: 'md:mt-auto')]),
          ),
        );

        expect(
          tester.getRect(find.text('B price')).top,
          bottom ? cardOf(tester, 'B').bottom - inset - 20 : inset + 20,
        );
      }
    });

    testWidgets('a mt-auto child of a scrolled grid is at the bottom too', (
      tester,
    ) async {
      setWidth(tester, 390);
      await tester.pumpWidget(
        wrapWithTheme(
          SingleChildScrollView(child: grid([tallCard, priceCard('B')])),
        ),
      );

      expect(tester.takeException(), isNull);
      expect(
        tester.getRect(find.text('B price')).bottom,
        cardOf(tester, 'B').bottom - inset,
      );
    });
  });

  group('grid items-stretch cell height from style (#463)', () {
    testWidgets('reads a style height of the WDiv inside a WAnchor', (
      tester,
    ) async {
      setWidth(tester, 390);
      await tester.pumpWidget(
        wrapWithTheme(
          grid([
            tallCard,
            const WAnchor(
              child: WDiv(
                style: WindStyle(height: 40),
                className: 'border',
                child: WText('B'),
              ),
            ),
          ]),
        ),
      );

      expect(cardOf(tester, 'B').height, 40);
      expect(cardOf(tester, 'B').top, 0);
    });

    testWidgets('reads the states of the WDiv inside a WAnchor', (
      tester,
    ) async {
      setWidth(tester, 390);
      await tester.pumpWidget(
        wrapWithTheme(
          grid([
            tallCard,
            const WAnchor(
              child: WDiv(
                states: {'selected'},
                className: 'selected:h-10 border',
                child: WText('B'),
              ),
            ),
          ]),
        ),
      );

      expect(cardOf(tester, 'B').height, 40);
    });
  });

  group('WindFlexColumn dry layout (#463)', () {
    final Map<String, Widget> shapes = {
      'mt-auto': grid([tallCard, priceCard('B')]),
      'justify-between': grid([
        tallCard,
        priceCard(
          'B',
          className: 'flex flex-col justify-between p-2 border',
          priceClass: '',
        ),
      ]),
      'flex-1': grid([
        tallCard,
        const WDiv(
          className: 'flex flex-col p-2 border',
          children: [
            WText('B'),
            WDiv(className: 'flex-1', child: WText('middle')),
            WText('B price'),
          ],
        ),
      ]),
      'lone flex-1 items-stretch': grid([
        tallCard,
        const WDiv(
          className: 'flex flex-col items-stretch p-2 border',
          child: WDiv(className: 'flex-1', child: WText('m')),
        ),
      ]),
      'centred flex-1': grid([
        tallCard,
        const WDiv(
          className: 'flex flex-col items-center p-2 border',
          children: [
            WDiv(className: 'flex-1 w-4', child: WText('m')),
            WText('B foot'),
          ],
        ),
      ]),
      'unequal flex-1 with a gap': grid([
        const WDiv(
          className: 'flex flex-col gap-2 border',
          children: [
            WDiv(className: 'flex-1', child: WText('one')),
            WDiv(
              className: 'flex-1 flex flex-col',
              children: [WText('two'), WText('three'), WText('four')],
            ),
          ],
        ),
        const WDiv(className: 'border', child: WText('D')),
      ]),
    };

    for (final MapEntry<String, Widget> shape in shapes.entries) {
      testWidgets('matches the layout for ${shape.key}', (tester) async {
        setWidth(tester, 390);
        await tester.pumpWidget(wrapWithTheme(shape.value));

        final Iterable<RenderBox> columns = tester.renderObjectList<RenderBox>(
          find.byType(WindFlexColumn),
        );
        expect(columns, isNotEmpty);
        for (final RenderBox column in columns) {
          expect(column.getDryLayout(column.constraints), column.size);
        }
      });
    }

    testWidgets('follows growsNaturally on a column that is on screen', (
      tester,
    ) async {
      Widget column({required bool growsNaturally, required double height}) =>
          MaterialApp(
            home: Align(
              alignment: Alignment.topLeft,
              child: ConstrainedBox(
                constraints: BoxConstraints(maxHeight: height),
                child: UnconstrainedBox(
                  constrainedAxis: growsNaturally
                      ? Axis.horizontal
                      : Axis.vertical,
                  child: WindFlexColumn(
                    autoTopMargins: const {},
                    growsNaturally: growsNaturally,
                    children: const [
                      Expanded(child: SizedBox(width: 20, height: 30)),
                      SizedBox(width: 20, height: 10),
                    ],
                  ),
                ),
              ),
            ),
          );
      final Finder finder = find.byType(WindFlexColumn);

      await tester.pumpWidget(column(growsNaturally: false, height: 100));
      final RenderBox box = tester.renderObject<RenderBox>(finder);
      expect(box.size.height, 100);
      expect(box.getDryLayout(box.constraints), box.size);

      await tester.pumpWidget(column(growsNaturally: true, height: 100));
      expect(tester.takeException(), isNull);
      expect(tester.renderObject(finder), same(box));
      expect(box.size.height, 40);
      expect(box.getDryLayout(box.constraints), box.size);
    });
  });

  group('grid items-stretch leaves what CSS leaves (#463)', () {
    testWidgets('a cell with its own h-* keeps its height at the top', (
      tester,
    ) async {
      setWidth(tester, 390);
      await tester.pumpWidget(
        wrapWithTheme(
          grid([
            tallCard,
            const WDiv(className: 'h-10 border', child: WText('B')),
            const WAnchor(
              child: WDiv(className: 'h-10 border', child: WText('C')),
            ),
          ]),
        ),
      );

      for (final name in ['B', 'C']) {
        expect(cardOf(tester, name).height, 40);
        expect(cardOf(tester, name).top, 0);
      }
    });

    testWidgets('a cell that gets a h-* while it is on screen leaves the row '
        'height', (tester) async {
      setWidth(tester, 390);
      Widget cells(String className) => wrapWithTheme(
        grid([tallCard, WDiv(className: className, child: const WText('B'))]),
      );

      await tester.pumpWidget(cells('h-full border'));
      expect(cardOf(tester, 'B').height, cardOf(tester, 'A').height);

      await tester.pumpWidget(cells('h-10 border'));
      expect(cardOf(tester, 'B').height, 40);
    });

    testWidgets('a size-* cell keeps its height and a h-full cell stretches', (
      tester,
    ) async {
      setWidth(tester, 900);
      await tester.pumpWidget(
        wrapWithTheme(
          grid([
            tallCard,
            const WDiv(className: 'size-8 border', child: WText('s')),
            const WDiv(className: 'h-full border', child: WText('f')),
          ]),
        ),
      );

      expect(tester.takeException(), isNull);
      expect(cardOf(tester, 's').height, 32);
      expect(cardOf(tester, 'f').height, cardOf(tester, 'A').height);
    });

    testWidgets('self-* keeps its own height and place', (tester) async {
      setWidth(tester, 900);
      await tester.pumpWidget(
        wrapWithTheme(
          grid([
            tallCard,
            const WDiv(className: 'self-start border', child: WText('s')),
            const WDiv(className: 'self-center border', child: WText('c')),
            const WDiv(className: 'self-end border', child: WText('e')),
            const WDiv(className: 'self-end h-10 border', child: WText('h')),
          ], cols: 'grid-cols-5'),
        ),
      );

      final Rect row = cardOf(tester, 'A');
      expect(cardOf(tester, 's').top, 0);
      expect(cardOf(tester, 's').height, 22);
      expect(cardOf(tester, 'c').height, 22);
      expect(cardOf(tester, 'c').center.dy, row.center.dy);
      expect(cardOf(tester, 'e').height, 22);
      expect(cardOf(tester, 'e').bottom, row.bottom);
      expect(cardOf(tester, 'h').height, 40);
      expect(cardOf(tester, 'h').bottom, row.bottom);
    });

    for (final width in [390.0, 900.0]) {
      for (final scrolls in [false, true]) {
        testWidgets('mixed cells lay out at $width px, scroll: $scrolls', (
          tester,
        ) async {
          setWidth(tester, width);
          final Widget body = grid([
            WDiv(
              className: 'flex flex-col border',
              children: [
                WDiv(
                  className: 'aspect-video bg-gray-200',
                  child: WImage(
                    src: 'https://example.com/a.png',
                    errorBuilder: (_, _, _) => const SizedBox(),
                  ),
                ),
                const WText('image'),
              ],
            ),
            const WText('text alone'),
            const WButton(child: WText('button')),
            WAnchor(onTap: () {}, child: priceCard('anchored')),
            Builder(builder: (context) => priceCard('built')),
            const WDiv(
              className: 'grid grid-cols-2 items-stretch',
              children: [WText('n1'), WText('n2')],
            ),
            const WDiv(
              className: 'col-span-2 flex flex-col justify-between border',
              children: [WText('wide'), WText('end')],
            ),
          ]);
          await tester.pumpWidget(
            wrapWithTheme(scrolls ? SingleChildScrollView(child: body) : body),
          );

          expect(tester.takeException(), isNull);
          expect(find.text('wide'), findsOneWidget);
        });
      }
    }
  });

  group('grid items-stretch keeps state (#463)', () {
    Widget fieldGrid(String cols, {required bool taller}) => wrapWithTheme(
      grid([
        const WDiv(className: 'flex flex-col', children: [WInput()]),
        WDiv(
          className: 'flex flex-col',
          children: [
            const WText('b'),
            if (taller) ...const [WText('c'), WText('d'), WText('e')],
          ],
        ),
      ], cols: cols),
    );

    testWidgets('a field keeps its text when a taller sibling arrives', (
      tester,
    ) async {
      setWidth(tester, 390);
      await tester.pumpWidget(fieldGrid('grid-cols-2', taller: false));
      await tester.enterText(find.byType(EditableText), 'typed');

      await tester.pumpWidget(fieldGrid('grid-cols-2', taller: true));

      expect(find.text('typed'), findsOneWidget);
    });

    testWidgets('a field keeps its text when the column count changes', (
      tester,
    ) async {
      setWidth(tester, 390);
      await tester.pumpWidget(
        fieldGrid('grid-cols-1 md:grid-cols-2', taller: true),
      );
      await tester.enterText(find.byType(EditableText), 'typed');

      setWidth(tester, 900);
      await tester.pumpWidget(
        fieldGrid('grid-cols-1 md:grid-cols-2', taller: true),
      );

      expect(find.text('typed'), findsOneWidget);
    });

    testWidgets('a field keeps its text when a mt-auto sibling arrives', (
      tester,
    ) async {
      setWidth(tester, 390);
      Widget build({required bool footer}) => wrapWithTheme(
        grid([
          tallCard,
          WDiv(
            className: 'flex flex-col',
            children: [
              const WInput(),
              if (footer) const WText('footer', className: 'mt-auto'),
            ],
          ),
        ]),
      );
      await tester.pumpWidget(build(footer: false));
      await tester.enterText(find.byType(EditableText), 'typed');

      await tester.pumpWidget(build(footer: true));

      expect(find.text('typed'), findsOneWidget);
    });
  });

  group('mt-auto in a flex column (#463)', () {
    testWidgets('pushes the child to the bottom of a column with a height', (
      tester,
    ) async {
      await tester.pumpWidget(
        wrapWithTheme(
          const WDiv(
            className: 'flex flex-col h-40',
            children: [
              WText('top'),
              WText('bottom', className: 'mt-auto'),
            ],
          ),
        ),
      );

      expect(tester.getRect(find.text('bottom')).bottom, 160);
    });

    testWidgets('pushes in a column given a min height or a flex share', (
      tester,
    ) async {
      for (final (parent, column, bottom) in [
        ('flex flex-col', 'flex flex-col min-h-[100px]', 100.0),
        ('flex flex-col h-40', 'flex-1 flex flex-col', 160.0),
        ('h-40', 'flex flex-col h-full', 160.0),
      ]) {
        await tester.pumpWidget(
          wrapWithTheme(
            WDiv(
              className: parent,
              children: [
                WDiv(
                  className: column,
                  children: const [
                    WText('top'),
                    WText('bottom', className: 'mt-auto'),
                  ],
                ),
              ],
            ),
          ),
        );

        expect(tester.getRect(find.text('bottom')).bottom, bottom);
      }
    });

    testWidgets('shares the free height between two children', (tester) async {
      await tester.pumpWidget(
        wrapWithTheme(
          const WDiv(
            className: 'flex flex-col h-40',
            children: [
              WText('a', className: 'mt-auto'),
              WText('b', className: 'mt-auto'),
            ],
          ),
        ),
      );

      expect(tester.getRect(find.text('a')).top, 60);
      expect(tester.getRect(find.text('b')).bottom, 160);
    });

    testWidgets('pushes a single child given as child', (tester) async {
      await tester.pumpWidget(
        wrapWithTheme(
          const WDiv(
            className: 'flex flex-col h-40',
            child: WText('only', className: 'mt-auto'),
          ),
        ),
      );

      expect(tester.getRect(find.text('only')).bottom, 160);
    });

    testWidgets('puts the free height above the child in flex-col-reverse', (
      tester,
    ) async {
      await tester.pumpWidget(
        wrapWithTheme(
          const WDiv(
            className: 'flex flex-col-reverse h-40',
            children: [
              WText('first', className: 'mt-auto'),
              WText('second'),
            ],
          ),
        ),
      );

      // CSS: `second` is above `first`, whose top margin takes the free space.
      expect(tester.getRect(find.text('second')).top, 0);
      expect(tester.getRect(find.text('first')).bottom, 160);
    });

    testWidgets('a hidden mt-auto child takes no free height', (tester) async {
      setWidth(tester, 390);
      for (final (className, footer, expected) in [
        ('flex flex-col h-40 justify-center', false, 70.0),
        ('flex flex-col h-40', true, 20.0),
      ]) {
        await tester.pumpWidget(
          wrapWithTheme(
            WDiv(
              className: className,
              children: [
                const WText('title'),
                const WText('hidden', className: 'mt-auto hidden md:block'),
                if (footer) const WText('footer'),
              ],
            ),
          ),
        );

        final Finder measured = find.text(footer ? 'footer' : 'title');
        expect(tester.getRect(measured).top, expected, reason: className);
      }
    });

    testWidgets('reads marginTopAuto from style', (tester) async {
      for (final Widget child in const [
        WText('low', style: WindStyle(marginTopAuto: true)),
        WDiv(style: WindStyle(marginTopAuto: true), child: WText('low')),
        WAnchor(
          child: WDiv(
            style: WindStyle(marginTopAuto: true),
            child: WText('low'),
          ),
        ),
      ]) {
        await tester.pumpWidget(
          wrapWithTheme(
            WDiv(
              className: 'flex flex-col h-40',
              children: [const WText('top'), child],
            ),
          ),
        );

        expect(tester.getRect(find.text('low')).bottom, 160);
      }
    });

    testWidgets('reads a state from an enclosing WAnchor', (tester) async {
      await tester.pumpWidget(
        wrapWithTheme(
          const WAnchor(
            states: {'selected'},
            child: WDiv(
              className: 'flex flex-col h-40',
              children: [
                WText('top'),
                WText('low', className: 'selected:mt-auto'),
              ],
            ),
          ),
        ),
      );

      expect(tester.getRect(find.text('low')).bottom, 160);
    });

    testWidgets('a mt-4 class replaces marginTopAuto from style', (
      tester,
    ) async {
      await tester.pumpWidget(
        wrapWithTheme(
          const WDiv(
            className: 'flex flex-col h-40',
            children: [
              WText('top'),
              WText(
                'low',
                style: WindStyle(marginTopAuto: true),
                className: 'mt-4',
              ),
            ],
          ),
        ),
      );

      expect(tester.getRect(find.text('low')).top, 36);
    });

    testWidgets('a later mt-4 replaces mt-auto', (tester) async {
      await tester.pumpWidget(
        wrapWithTheme(
          const WDiv(
            className: 'flex flex-col h-40',
            children: [
              WText('top'),
              WText('low', className: 'mt-auto mt-4'),
            ],
          ),
        ),
      );

      expect(tester.getRect(find.text('low')).top, 36);
    });
  });
}
