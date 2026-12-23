import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:wind_kit/wind_kit.dart';

void main() {
  setUp(WindParser.clearCache);

  /// [child] in the top left of a page, free to be up to 400 wide.
  Future<void> pump(WidgetTester tester, Widget child) => tester.pumpWidget(
    MaterialApp(
      home: WindTheme(
        data: WindThemeData(syncWithSystem: false),
        child: Scaffold(
          body: Align(
            alignment: Alignment.topLeft,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 400),
              child: child,
            ),
          ),
        ),
      ),
    ),
  );

  Rect boxOf(WidgetTester tester) => tester.getRect(find.byType(WText));

  /// Where the letters of the text are drawn, in the page.
  Rect lettersOf(WidgetTester tester) {
    final RenderParagraph paragraph = tester.renderObject(
      find.descendant(of: find.byType(WText), matching: find.byType(RichText)),
    );
    final Rect line = paragraph
        .getBoxesForSelection(
          const TextSelection(baseOffset: 0, extentOffset: 2),
        )
        .first
        .toRect();

    return line.shift(paragraph.localToGlobal(Offset.zero));
  }

  Widget column(String className) => WDiv(
    className: 'flex flex-col items-start w-full',
    children: [WText('Hi', className: 'text-base $className')],
  );

  group('WText with w-full', () {
    testWidgets('fills a column that starts its children', (tester) async {
      await pump(tester, column('w-full text-center'));

      expect(boxOf(tester).width, 400);
      expect(lettersOf(tester).center.dx, moreOrLessEquals(200));
    });

    testWidgets('fills it when selectable, and as a paragraph', (tester) async {
      for (final Widget text in [
        const WText('Hi', className: 'w-full text-right', selectable: true),
        const WText.rich([WSpan('Hi')], className: 'w-full text-right'),
      ]) {
        await pump(
          tester,
          WDiv(className: 'flex flex-col items-start w-full', children: [text]),
        );

        expect(boxOf(tester).width, 400);
      }
    });

    testWidgets('leaves room for its padding and margin', (tester) async {
      await pump(tester, column('w-full px-4 mx-2'));

      expect(boxOf(tester).width, 400);
      expect(
        tester
            .getSize(
              find.descendant(
                of: find.byType(WText),
                matching: find.byType(RichText),
              ),
            )
            .width,
        400 - 32 - 16,
      );
    });

    testWidgets('paints its background across the width', (tester) async {
      await pump(tester, column('w-full bg-red-500'));

      expect(tester.getSize(find.byType(DecoratedBox).last).width, 400);
    });

    testWidgets('stops at max-w-*', (tester) async {
      await pump(tester, column('w-full max-w-[250px]'));

      expect(boxOf(tester).width, 250);
    });

    testWidgets('takes a share of a row', (tester) async {
      await pump(
        tester,
        const WDiv(
          className: 'flex flex-row w-full',
          children: [
            WDiv(className: 'w-20 h-4'),
            WText('Hi', className: 'w-full text-center'),
          ],
        ),
      );

      expect(boxOf(tester).left, 80);
      expect(boxOf(tester).width, 320);
    });

    testWidgets('fills a relative box in the flow', (tester) async {
      await pump(
        tester,
        const WDiv(
          className: 'relative w-60 h-20',
          children: [
            WText('Hi', className: 'w-full text-center'),
            WDiv(className: 'absolute top-0 left-0 w-2 h-2'),
          ],
        ),
      );

      expect(boxOf(tester).width, 240);
    });

    testWidgets('keeps its content width where the width is unbounded', (
      tester,
    ) async {
      await pump(tester, const WText('Hi', className: 'text-base'));
      final double content = boxOf(tester).width;

      for (final Widget parent in [
        const Row(children: [WText('Hi', className: 'text-base w-full')]),
        const Row(children: [WText('Hi', className: 'text-base w-1/2')]),
        const SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: WText('Hi', className: 'text-base w-full'),
        ),
        const WDiv(
          className: 'flex flex-row overflow-x-auto w-full',
          children: [WText('Hi', className: 'text-base w-full')],
        ),
        const WDiv(
          className: 'relative w-60 h-20',
          children: [WText('Hi', className: 'text-base absolute top-0 w-full')],
        ),
      ]) {
        await pump(tester, parent);

        expect(tester.takeException(), isNull);
        expect(boxOf(tester).width, content, reason: '$parent');
      }
    });

    testWidgets('measures by its content in an intrinsic pass', (tester) async {
      await pump(
        tester,
        const IntrinsicWidth(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SizedBox(width: 120, height: 10),
              WText('Hi', className: 'w-full text-center'),
            ],
          ),
        ),
      );

      expect(boxOf(tester).width, 120);
    });
  });

  group('WText with another width class', () {
    testWidgets('takes a fraction, under a prefix too', (tester) async {
      await pump(tester, column('w-1/2'));
      expect(boxOf(tester).width, 200);

      await pump(tester, column('md:w-1/4'));
      expect(boxOf(tester).width, 100);

      await pump(tester, column('w-1/2 max-w-[250px]'));
      expect(boxOf(tester).width, 200);
    });

    testWidgets('keeps a fixed width and a maximum as they are', (
      tester,
    ) async {
      await pump(tester, column('w-32'));
      expect(boxOf(tester).width, 128);

      await pump(tester, column(''));
      final double content = boxOf(tester).width;
      await pump(tester, column('max-w-[250px]'));
      expect(boxOf(tester).width, content);
    });
  });
}
