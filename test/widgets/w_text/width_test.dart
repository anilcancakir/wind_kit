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

    testWidgets('is measured before layout as it is laid out', (tester) async {
      await pump(
        tester,
        const WText(
          'A sentence long enough to break into some lines',
          className: 'text-base w-1/4',
        ),
      );

      final RenderBox box = tester.renderObject(find.byType(WText));
      final Size laidOut = box.size;
      expect(laidOut.width, 100);
      expect(box.getMinIntrinsicHeight(400), laidOut.height);
      expect(box.getMaxIntrinsicHeight(400), laidOut.height);
      expect(box.getDryLayout(box.constraints), laidOut);
      expect(
        box.getDryBaseline(box.constraints, TextBaseline.alphabetic),
        isNotNull,
      );
    });

    testWidgets('is measured no wider than its parent', (tester) async {
      await pump(
        tester,
        const IntrinsicHeight(
          child: WText(
            'A sentence of more than 400 but less than 800',
            className: 'text-base w-full min-w-[800px]',
          ),
        ),
      );

      final RenderParagraph paragraph = tester.renderObject(
        find.descendant(
          of: find.byType(WText),
          matching: find.byType(RichText),
        ),
      );
      expect(boxOf(tester).width, 400);
      expect(
        paragraph.size.height,
        paragraph.getMaxIntrinsicHeight(paragraph.size.width),
      );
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

  group('WText in a WDiv row', () {
    Widget row(String className, String text) => WDiv(
      className: 'flex flex-row w-full $className',
      children: [
        const WDiv(className: 'w-20 h-4'),
        WText('Hi', className: 'text-base $text'),
      ],
    );

    testWidgets('takes no fraction of a plain row, but a basis or a share', (
      tester,
    ) async {
      await pump(tester, row('', ''));
      final double content = boxOf(tester).width;

      await pump(tester, row('', 'w-1/2'));
      expect(boxOf(tester).width, content);
      await pump(tester, row('', 'md:w-full'));
      expect(boxOf(tester).width, content);

      await pump(tester, row('', 'basis-1/2'));
      expect(boxOf(tester).width, 200);
      await pump(tester, row('', 'flex-1'));
      expect(boxOf(tester).width, 320);
      await pump(tester, row('', 'md:flex-1'));
      expect(boxOf(tester).width, 320);
    });

    testWidgets('takes a fraction of its equal share where a row makes one', (
      tester,
    ) async {
      for (final String shared in ['justify-between', 'overflow-hidden']) {
        await pump(tester, row(shared, 'w-1/2'));

        expect(boxOf(tester).width, 100, reason: shared);
      }
    });
  });

  group('WText with a width that changes', () {
    testWidgets('follows a new fraction and a new limit', (tester) async {
      await pump(tester, column('w-full'));
      expect(boxOf(tester).width, 400);

      await pump(tester, column('w-1/2'));
      expect(boxOf(tester).width, 200);

      await pump(tester, column('w-1/2 max-w-[150px]'));
      expect(boxOf(tester).width, 150);

      await pump(tester, column('w-1/2 max-w-[120px]'));
      expect(boxOf(tester).width, 120);
    });

    testWidgets('keeps its state when a prefixed fraction flips', (
      tester,
    ) async {
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);

      for (final (String width, double wide) in [
        ('md:w-full', 400.0),
        ('md:w-1/2', 200.0),
        ('md:w-[25%]', 100.0),
        ('half', 200.0),
        ('w-10 md:w-full', 400.0),
        ('w-10 md:w-1/2 lg:w-20', 200.0),
      ]) {
        final Widget text = WindTheme(
          data: WindThemeData(
            syncWithSystem: false,
            aliases: const {'half': 'md:w-1/2'},
          ),
          child: WText('Hi', className: width, selectable: true),
        );
        tester.view.physicalSize = const Size(600, 600);
        await pump(tester, text);
        final State before = tester.state(find.byType(EditableText));
        expect(boxOf(tester).width, lessThan(60), reason: width);

        tester.view.physicalSize = const Size(900, 600);
        await pump(tester, text);
        expect(boxOf(tester).width, wide, reason: width);
        expect(
          tester.state(find.byType(EditableText)),
          same(before),
          reason: width,
        );
        await tester.pumpWidget(const SizedBox());
      }
    });
  });

  testWidgets('WText keeps its state when a class changes the width of its '
      'base style', (tester) async {
    for (final (WindStyle base, String className, double off, double on) in [
      (const WindStyle(width: 128), 'selected:w-full', 128.0, 400.0),
      (const WindStyle(widthFactor: 1), 'selected:w-32', 400.0, 128.0),
    ]) {
      Widget text(Set<String> states) => WText(
        'Hi',
        style: base,
        className: className,
        states: states,
        selectable: true,
      );

      await pump(tester, text(const {}));
      final State before = tester.state(find.byType(EditableText));
      expect(boxOf(tester).width, off, reason: className);

      await pump(tester, text(const {'selected'}));
      expect(boxOf(tester).width, on, reason: className);
      expect(
        tester.state(find.byType(EditableText)),
        same(before),
        reason: className,
      );
      await tester.pumpWidget(const SizedBox());
    }
  });

  group('WText with another width class', () {
    testWidgets('takes the last of a fixed width and a fraction', (
      tester,
    ) async {
      await pump(tester, column('w-full md:w-32'));
      expect(boxOf(tester).width, 128);

      await pump(tester, column('w-1/2 md:w-20'));
      expect(boxOf(tester).width, 80);

      await pump(tester, column('w-32 md:w-full'));
      expect(boxOf(tester).width, 400);
    });

    testWidgets('takes the share after its padding', (tester) async {
      await pump(tester, column('w-1/2 px-4'));

      expect(boxOf(tester).width, 216);
    });

    testWidgets('fills a column that centres its children', (tester) async {
      await pump(
        tester,
        const WDiv(
          className: 'flex flex-col items-center w-full',
          children: [WText('Hi', className: 'text-base w-full')],
        ),
      );

      expect(boxOf(tester).width, 400);
      expect(lettersOf(tester).left, moreOrLessEquals(0, epsilon: 1));
    });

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
