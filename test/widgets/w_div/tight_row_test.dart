import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:wind_kit/src/widgets/wind_tight_row.dart';
import 'package:wind_kit/wind_kit.dart';

/// `flex-stack-tight` on a two-child `flex-row`: the first child fills what the
/// second leaves, and the second moves under it only when the first would get
/// less than its narrowest width (#488).
const Key start = Key('start');
const Key end = Key('end');

/// A child of a fixed narrowest and widest [width].
Widget box(Key key, double width, double height) =>
    SizedBox(key: key, width: width, height: height);

WDiv row(String classes, {Widget? first, Widget? second}) => WDiv(
  className: 'flex flex-row flex-stack-tight $classes',
  children: [first ?? box(start, 100, 20), second ?? box(end, 60, 40)],
);

/// [child] in a box [width] wide, on a screen [screen] wide.
Future<void> pumpIn(
  WidgetTester tester,
  double width,
  Widget child, {
  double screen = 900,
  TextDirection direction = TextDirection.ltr,
  double textScale = 1,
}) {
  tester.view.physicalSize = Size(screen, 800);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);

  return tester.pumpWidget(
    MaterialApp(
      builder: (context, app) => MediaQuery(
        data: MediaQuery.of(context)
            .copyWith(textScaler: TextScaler.linear(textScale)),
        child: Directionality(textDirection: direction, child: app!),
      ),
      home: WindTheme(
        data: WindThemeData(),
        child: Scaffold(
          body: Align(
            alignment: Alignment.topLeft,
            child: SizedBox(width: width, child: child),
          ),
        ),
      ),
    ),
  );
}

Rect rectOf(WidgetTester tester, Key key) => tester.getRect(find.byKey(key));

RenderBox rowBox(WidgetTester tester) =>
    tester.renderObject<RenderBox>(find.byType(WDiv).first);

class Probe extends StatefulWidget {
  const Probe({super.key, required this.width});

  final double width;

  @override
  State<Probe> createState() => _ProbeState();
}

class _ProbeState extends State<Probe> {
  @override
  Widget build(BuildContext context) =>
      SizedBox(width: widget.width, height: 20);
}

void main() {
  setUp(WindParser.clearCache);

  group('flex-stack-tight', () {
    testWidgets('fills the first child with what the second leaves', (
      tester,
    ) async {
      await pumpIn(tester, 300, row('gap-x-4 gap-y-2'));

      expect(rectOf(tester, start), const Rect.fromLTWH(0, 0, 224, 20));
      expect(rectOf(tester, end), const Rect.fromLTWH(240, 0, 60, 40));
      expect(rowBox(tester).size, const Size(300, 40));
    });

    testWidgets('keeps one line while the narrowest widths fit', (
      tester,
    ) async {
      await pumpIn(tester, 176, row('gap-x-4'));

      expect(rectOf(tester, start), const Rect.fromLTWH(0, 0, 100, 20));
      expect(rectOf(tester, end), const Rect.fromLTWH(116, 0, 60, 40));
    });

    testWidgets('moves the second child under the first when tight', (
      tester,
    ) async {
      await pumpIn(tester, 170, row('gap-x-4 gap-y-2'));

      expect(rectOf(tester, start), const Rect.fromLTWH(0, 0, 170, 20));
      expect(rectOf(tester, end), const Rect.fromLTWH(110, 28, 60, 40));
      expect(rowBox(tester).size, const Size(170, 68));
    });

    testWidgets('puts the stacked end at the start with -start', (
      tester,
    ) async {
      await pumpIn(tester, 150, row('flex-stack-tight-start'));

      expect(rectOf(tester, end), const Rect.fromLTWH(0, 20, 60, 40));
    });

    testWidgets('takes the last of the two classes at a breakpoint', (
      tester,
    ) async {
      const String classes = 'flex-stack-tight-start md:flex-stack-tight';

      await pumpIn(tester, 150, row(classes), screen: 400);
      expect(rectOf(tester, end).left, 0);

      await pumpIn(tester, 150, row(classes), screen: 900);
      expect(rectOf(tester, end).right, 150);
    });

    testWidgets('wraps the first child beside the second before it stacks', (
      tester,
    ) async {
      // 16px test glyphs: the longest word is under 200px, the line is not.
      await pumpIn(
        tester,
        260,
        row(
          '',
          first: const WDiv(
            key: start,
            child: WText('longword and more words'),
          ),
        ),
      );

      expect(rectOf(tester, end).top, 0);
      expect(rectOf(tester, start).width, 200);
      expect(rectOf(tester, start).height, greaterThan(30));
    });

    testWidgets('stacks at a larger text scale', (tester) async {
      Widget build() => row('', first: const WText('longword', key: start));

      await pumpIn(tester, 220, build());
      expect(rectOf(tester, end).top, 0);

      await pumpIn(tester, 220, build(), textScale: 2);
      expect(rectOf(tester, end).top, rectOf(tester, start).bottom);
    });

    testWidgets('gives each child the full width when stacked', (tester) async {
      await pumpIn(
        tester,
        150,
        row(
          '',
          second: WDiv(
            key: end,
            className: 'w-full',
            child: box(const Key('content'), 60, 40),
          ),
        ),
      );

      expect(rectOf(tester, start).width, 150);
      expect(rectOf(tester, end).width, 150);
    });

    for (final String basis in ['basis-1/2', 'basis-[40px]']) {
      testWidgets('ignores $basis on a child', (tester) async {
        await pumpIn(
          tester,
          300,
          row(
            '',
            first: WDiv(key: start, className: '$basis h-5'),
          ),
        );

        expect(tester.takeException(), isNull);
        expect(rectOf(tester, start).width, 240);
      });
    }

    testWidgets('takes a flex-1 child', (tester) async {
      await pumpIn(
        tester,
        300,
        row(
          '',
          first: const WDiv(key: start, className: 'flex-1 h-5'),
        ),
      );

      expect(rectOf(tester, start).width, 240);
      expect(rectOf(tester, end).left, 240);
    });
  });

  group('flex-stack-tight items', () {
    for (final (String classes, double top, double height) in [
      ('', 0, 20),
      ('items-center', 10, 20),
      ('items-end', 20, 20),
    ]) {
      testWidgets('places the first child with "$classes"', (tester) async {
        await pumpIn(tester, 300, row(classes));

        expect(rectOf(tester, start).top, top);
        expect(rectOf(tester, start).height, height);
      });
    }

    testWidgets('stretches to the tallest child without a bounded height', (
      tester,
    ) async {
      await pumpIn(
        tester,
        300,
        SingleChildScrollView(child: row('items-stretch')),
      );

      expect(rectOf(tester, start).height, 40);
      expect(rowBox(tester).size.height, 40);
    });

    // Stacked, the two share the height of the row, so neither may take it all.
    for (final String self in const [
      'self-start',
      'self-center',
      'self-end',
      'self-stretch',
    ]) {
      testWidgets('keeps a stacked "$self" child inside a bounded row', (
        tester,
      ) async {
        await pumpIn(
          tester,
          150,
          row(
            'h-24',
            first: WDiv(key: start, className: '$self w-[100px] h-[20px]'),
            second: WDiv(key: end, className: '$self w-[60px] h-[40px]'),
          ),
        );

        expect(tester.takeException(), isNull);
        expect(rectOf(tester, start).top, 0);
        expect(rectOf(tester, end).top, 20);
        expect(rectOf(tester, end).height, 40);
        expect(rowBox(tester).size.height, 96);

        final RenderBox tight = tester.renderObject<RenderBox>(
          find.byType(WindTightRow),
        );
        expect(tight.getMaxIntrinsicHeight(150), 60);
        expect(tight.getDryLayout(tight.constraints), tight.size);
      });
    }

    testWidgets('takes a tap on a stacked self-center child', (tester) async {
      int taps = 0;
      await pumpIn(
        tester,
        150,
        row(
          'h-24',
          first: const WDiv(className: 'self-center w-[100px] h-[20px]'),
          second: WButton(
            key: end,
            className: 'self-center w-[60px] h-[40px]',
            onTap: () => taps++,
            child: const SizedBox.shrink(),
          ),
        ),
      );

      // Through the boxes of the button's anchor.
      expect(rectOf(tester, end).top, 20);
      expect(rectOf(tester, end).height, 40);
      await tester.tap(find.byKey(end));

      expect(taps, 1);
    });

    // A child that needs more than the row keeps all of it, as in a plain row.
    for (final (String name, Widget child) in const [
      ('a tall box', SizedBox(width: 60, height: 300)),
      (
        'a scrolling div',
        WDiv(
          className: 'overflow-y-auto w-[60px]',
          child: SizedBox(width: 40, height: 300),
        ),
      ),
    ]) {
      testWidgets('leaves $name the whole height once stacked', (tester) async {
        await pumpIn(
          tester,
          150,
          row(
            'h-24',
            second: KeyedSubtree(key: end, child: child),
          ),
        );

        expect(tester.takeException(), isNull);
        expect(rectOf(tester, end).height, 96);
      });
    }

    for (final String classes in const [
      'mx-auto w-[60px] h-[40px]',
      'self-center mx-auto w-[60px] h-[40px]',
    ]) {
      testWidgets('keeps a stacked "$classes" child inside the row', (
        tester,
      ) async {
        await pumpIn(
          tester,
          150,
          row(
            'h-24',
            first: const WDiv(
              key: start,
              className: 'mx-auto w-[100px] h-[20px]',
            ),
            second: WDiv(key: end, className: classes),
          ),
        );

        expect(tester.takeException(), isNull);
        expect(rectOf(tester, end).top, 20);
        expect(rectOf(tester, end).height, 40);
        expect(rowBox(tester).size.height, 96);
      });
    }

    testWidgets('keeps a shrink-wrapping list in a self-center box', (
      tester,
    ) async {
      await pumpIn(
        tester,
        150,
        row(
          'h-24',
          second: WDiv(
            key: end,
            className: 'self-center w-[60px]',
            child: ListView(
              shrinkWrap: true,
              children: const [SizedBox(height: 30)],
            ),
          ),
        ),
      );

      expect(tester.takeException(), isNull);
      expect(rectOf(tester, end).top, 20);
      expect(rectOf(tester, end).height, 30);
    });

    testWidgets('keeps a self-center child State while it stacks and back', (
      tester,
    ) async {
      final Widget tree = row(
        'h-24',
        second: const WDiv(
          key: end,
          className: 'self-center mx-auto',
          child: Probe(width: 60),
        ),
      );

      await pumpIn(tester, 300, tree);
      final State before = tester.state(find.byType(Probe));
      expect(rectOf(tester, end).height, 96);

      await pumpIn(tester, 150, tree);
      expect(rectOf(tester, end).height, 20);

      await pumpIn(tester, 300, tree);
      expect(rectOf(tester, end).height, 96);
      expect(tester.state(find.byType(Probe)), same(before));
    });

    // A lazy list answers no intrinsic height, so none may be asked of it.
    for (final (String name, Widget? first, Widget? second) in [
      ('first', SizedBox(key: start, width: 100, child: ListView()), null),
      ('second', null, SizedBox(key: end, width: 60, child: ListView())),
      (
        'self-center',
        null,
        WDiv(key: end, className: 'self-center w-[60px]', child: ListView()),
      ),
    ]) {
      testWidgets('lays out a stacked lazy list, $name', (tester) async {
        await pumpIn(tester, 150, row('h-24', first: first, second: second));

        expect(tester.takeException(), isNull);
        expect(rectOf(tester, first == null ? end : start).height, 96);
      });
    }

    testWidgets('stretches to a minimum height without a bounded one', (
      tester,
    ) async {
      await pumpIn(
        tester,
        300,
        SingleChildScrollView(child: row('min-h-[100px] items-stretch')),
      );

      expect(rectOf(tester, start).height, 100);
      expect(rectOf(tester, end).height, 100);
    });

    testWidgets('holds shifted baselines under IntrinsicHeight', (
      tester,
    ) async {
      await pumpIn(
        tester,
        230,
        SingleChildScrollView(
          child: IntrinsicHeight(
            child: row(
              'items-baseline',
              first: const WText('word and more words', key: start),
              second: const WText('b', key: end, className: 'text-4xl'),
            ),
          ),
        ),
      );

      expect(tester.takeException(), isNull);
      expect(rectOf(tester, start).top, greaterThan(0));
      expect(rectOf(tester, end).top, lessThan(rectOf(tester, start).bottom));
      expect(
        rowBox(tester).size.height,
        greaterThanOrEqualTo(rectOf(tester, start).bottom),
      );
    });

    testWidgets('aligns the baselines', (tester) async {
      await pumpIn(
        tester,
        300,
        row(
          'items-baseline',
          first: const WText('a', key: start),
          second: const WText('b', key: end, className: 'text-4xl'),
        ),
      );

      double baseline(Key key) {
        final RenderBox text = tester.renderObject<RenderBox>(
          find.descendant(of: find.byKey(key), matching: find.byType(RichText)),
        );

        return rectOf(tester, key).top +
            text.getDryBaseline(text.constraints, TextBaseline.alphabetic)!;
      }

      expect(baseline(start), moreOrLessEquals(baseline(end)));
      expect(rectOf(tester, start).top, greaterThan(0));
      expect(
        rowBox(
          tester,
        ).getDryBaseline(rowBox(tester).constraints, TextBaseline.alphabetic),
        moreOrLessEquals(baseline(end)),
      );
    });
  });

  group('flex-stack-tight direction', () {
    testWidgets('mirrors right to left', (tester) async {
      await pumpIn(tester, 300, row(''), direction: TextDirection.rtl);
      expect(rectOf(tester, start).left, 60);
      expect(rectOf(tester, end).left, 0);

      await pumpIn(tester, 150, row(''), direction: TextDirection.rtl);
      expect(rectOf(tester, end).left, 0);

      await pumpIn(
        tester,
        150,
        row('flex-stack-tight-start'),
        direction: TextDirection.rtl,
      );
      expect(rectOf(tester, end).right, 150);
    });

    testWidgets('mirrors with flex-row-reverse', (tester) async {
      await pumpIn(tester, 300, row('flex-row-reverse'));

      expect(rectOf(tester, start).left, 60);
      expect(rectOf(tester, end).left, 0);
    });
  });

  group('flex-stack-tight sizes', () {
    testWidgets('answers intrinsic sizes and dry layout', (tester) async {
      await pumpIn(tester, 300, row('gap-x-4 gap-y-2'));
      final RenderBox box = rowBox(tester);

      expect(box.getMinIntrinsicWidth(double.infinity), 100);
      expect(box.getMaxIntrinsicWidth(double.infinity), 176);
      expect(box.getMinIntrinsicHeight(300), 40);
      expect(box.getMaxIntrinsicHeight(170), 68);
      expect(box.getMaxIntrinsicHeight(double.infinity), 40);
      expect(
        box.getDryLayout(const BoxConstraints(maxWidth: 170)),
        const Size(170, 68),
      );
    });

    testWidgets('measures the stacked second child at the full width', (
      tester,
    ) async {
      await pumpIn(
        tester,
        150,
        row('', second: AspectRatio(aspectRatio: 2, child: box(end, 60, 30))),
      );

      expect(rowBox(tester).size.height, 95);
      expect(rowBox(tester).getMaxIntrinsicHeight(150), 95);
    });

    for (final double width in [300, 150]) {
      testWidgets('works inside IntrinsicHeight at $width', (tester) async {
        await pumpIn(
          tester,
          width,
          SingleChildScrollView(
            child: IntrinsicHeight(child: row('items-stretch')),
          ),
        );

        expect(tester.takeException(), isNull);
        expect(rowBox(tester).size.height, width == 300 ? 40 : 60);
      });
    }

    testWidgets('lays out on one line where the width is unbounded', (
      tester,
    ) async {
      await pumpIn(
        tester,
        150,
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: row('gap-x-4'),
        ),
      );

      expect(rowBox(tester).size, const Size(176, 40));
      expect(rectOf(tester, end).left, 116);
    });

    testWidgets('takes taps on the stacked child', (tester) async {
      int taps = 0;
      await pumpIn(
        tester,
        150,
        row(
          '',
          second: GestureDetector(
            onTap: () => taps++,
            behavior: HitTestBehavior.opaque,
            child: box(end, 60, 40),
          ),
        ),
      );

      await tester.tap(find.byType(GestureDetector));

      expect(taps, 1);
    });

    testWidgets('follows a changed gap', (tester) async {
      await pumpIn(tester, 300, row('gap-x-4'));
      await pumpIn(tester, 300, row('gap-x-8'));

      expect(rectOf(tester, start).width, 208);
    });
  });

  group('flex-stack-tight on a rebuild', () {
    testWidgets('follows a changed gap-y, side and alignment', (tester) async {
      await pumpIn(tester, 150, row('gap-y-2'));
      await pumpIn(tester, 150, row('gap-y-4 flex-stack-tight-start'));
      expect(rectOf(tester, end), const Rect.fromLTWH(0, 36, 60, 40));

      await pumpIn(tester, 300, row('items-start'));
      await pumpIn(tester, 300, row('items-end'));
      expect(rectOf(tester, start).top, 20);

      await pumpIn(tester, 300, row('items-baseline'));
      await pumpIn(tester, 300, row('items-start'));
      expect(rectOf(tester, start).top, 0);

      await pumpIn(tester, 300, row(''), direction: TextDirection.rtl);
      expect(rectOf(tester, end).left, 0);
    });

    for (final (double width, String name) in [
      (400, 'the lower of the two on one line'),
      (150, 'the first once stacked'),
    ]) {
      testWidgets('gives an outer row its baseline, $name', (tester) async {
        await pumpIn(
          tester,
          width + 40,
          WDiv(
            className: 'flex flex-row items-baseline',
            children: [
              const WText('o', key: Key('outer')),
              SizedBox(
                width: width,
                child: row(
                  'items-baseline',
                  first: const WText('longword', key: start),
                  second: const WText('b', key: end, className: 'text-4xl'),
                ),
              ),
            ],
          ),
        );

        double baseline(Key key) {
          final RenderBox text = tester.renderObject<RenderBox>(
            find.descendant(
              of: find.byKey(key),
              matching: find.byType(RichText),
            ),
          );

          return rectOf(tester, key).top +
              text.getDryBaseline(text.constraints, TextBaseline.alphabetic)!;
        }

        expect(baseline(const Key('outer')), moreOrLessEquals(baseline(start)));
      });
    }
  });

  group('flex-stack-tight state', () {
    testWidgets('keeps both children between the two layouts', (tester) async {
      Widget build() => row(
        '',
        first: const Probe(width: 100),
        second: const Probe(width: 60),
      );
      List<State> states() => tester.stateList(find.byType(Probe)).toList();

      await pumpIn(tester, 300, build());
      final List<State> before = states();

      await pumpIn(tester, 150, build());
      expect(states(), before);

      await pumpIn(tester, 300, build());
      expect(states(), before);
    });

    testWidgets('keeps both children when a breakpoint turns it on', (
      tester,
    ) async {
      const Widget build = WDiv(
        className: 'flex flex-row md:flex-stack-tight',
        children: [
          WDiv(className: 'flex-1', child: Probe(width: 100)),
          Probe(width: 60),
        ],
      );
      List<State> states() => tester.stateList(find.byType(Probe)).toList();

      await pumpIn(tester, 150, build, screen: 400);
      final List<State> before = states();

      await pumpIn(tester, 150, build, screen: 900);
      expect(tester.takeException(), isNull);
      expect(states(), before);

      await pumpIn(tester, 150, build, screen: 400);
      expect(tester.takeException(), isNull);
      expect(states(), before);
    });
  });

  group('flex-stack-tight with another number of children', () {
    for (final int count in [1, 3]) {
      testWidgets('says so and lays out $count as a plain row', (tester) async {
        final List<String> printed = [];
        final previous = debugPrint;
        debugPrint = (String? message, {int? wrapWidth}) =>
            printed.add(message!);

        try {
          await pumpIn(
            tester,
            150,
            WDiv(
              className: 'flex flex-row flex-stack-tight count-$count',
              children: [
                for (int i = 0; i < count; i++) box(Key('$i'), 40, 20),
              ],
            ),
          );
        } finally {
          debugPrint = previous;
        }

        expect(
          printed.where((String line) => line.contains('flex-stack-tight')),
          [contains('two children')],
        );
        for (int i = 0; i < count; i++) {
          expect(rectOf(tester, Key('$i')).left, 40.0 * i);
        }
      });
    }

    testWidgets('keeps the gaps of a plain row where it spreads', (
      tester,
    ) async {
      Future<List<double>> lefts(String classes) async {
        await pumpIn(
          tester,
          300,
          WDiv(
            className: 'flex flex-row justify-evenly gap-x-4 $classes',
            children: [for (int i = 0; i < 3; i++) box(Key('$i'), 40, 20)],
          ),
        );

        return [for (int i = 0; i < 3; i++) rectOf(tester, Key('$i')).left];
      }

      final List<double> plain = await lefts('');
      final List<String> printed = [];
      final previous = debugPrint;
      debugPrint = (String? message, {int? wrapWidth}) => printed.add(message!);
      late final List<double> tight;

      try {
        tight = await lefts('flex-stack-tight');
      } finally {
        debugPrint = previous;
      }

      expect(tight, plain);
      // The gaps are boxes among them, and are not children of the caller.
      expect(
        printed.where((String line) => line.contains('flex-stack-tight')),
        [contains('has 3;')],
      );
    });

    testWidgets('says so for a single child', (tester) async {
      final List<String> printed = [];
      final previous = debugPrint;
      debugPrint = (String? message, {int? wrapWidth}) => printed.add(message!);

      try {
        await pumpIn(
          tester,
          150,
          WDiv(
            className: 'flex flex-row flex-stack-tight single',
            child: box(start, 40, 20),
          ),
        );
      } finally {
        debugPrint = previous;
      }

      expect(
        printed.where((String line) => line.contains('two children')),
        hasLength(1),
      );
    });

    testWidgets('does not count an absolute child', (tester) async {
      await pumpIn(
        tester,
        150,
        WDiv(
          className: 'relative flex flex-row flex-stack-tight',
          children: [
            box(start, 100, 20),
            box(end, 60, 40),
            const WDiv(className: 'absolute top-0 right-0 w-2 h-2'),
          ],
        ),
      );

      expect(rectOf(tester, end).top, 20);
    });
  });

  testWidgets('a column ignores it', (tester) async {
    await pumpIn(tester, 300, row('flex-col'));

    expect(rectOf(tester, end).top, 20);
    expect(rectOf(tester, start).width, isNot(300));
  });
}
